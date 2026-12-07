import AppKit
import SwiftUI

/// A clear, borderless panel that never takes key focus, so the dock never pulls focus from the app in
/// use. The glass draws its own shadow, so the window draws none.
final class SideDockPanel: NSPanel {
    init() {
        super.init(
            contentRect: NSRect(x: 0, y: 0, width: 40, height: 120),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        level = .statusBar
        hidesOnDeactivate = false
        isMovable = false
        animationBehavior = .none
        isReleasedWhenClosed = false
        collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

/// Takes the first click on the dock as a click, not just as the click that brings its window forward.
final class SideDockHostingView<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

/// Owns the side dock: a small strip of usage rings that hugs the left or right edge of the screen with
/// the menu bar, plus the card that shows an account's limits while the pointer is over its ring.
@MainActor
final class SideDockController {
    private typealias DragStart = (kind: SideDockModel.Drag, mouse: NSPoint, position: Double, ringSize: Double, wasCollapsed: Bool)

    private let settings: SideDockSettings
    private let model = SideDockModel()
    private let panel = SideDockPanel()
    private let cardPanel = SideDockPanel()
    private let cardHost: NSHostingView<AnyView>
    private let container: AppContainer
    private var contentSize = CGSize(width: 40, height: 120)
    /// Whether the view has reported its real size yet; the dock slides in only once it has.
    private var hasMeasured = false
    private var cardSize = CGSize(width: SideDockCard.width, height: 120)
    private var hoveredID: String?
    private var hoverTask: Task<Void, Never>?
    private var cardHiding = false
    private var dockHiding = false
    /// While the dock slides out, swaps between rings and handle, and slides back, it owns the frame.
    private var folding = false
    private var drag: DragStart?
    private var dragMonitor: Any?
    private var screenObserver: NSObjectProtocol?

    /// How many points of dock width one point of ring size takes.
    private static let widthPerRingPoint: CGFloat = 1.45
    /// How far past the smallest size the edge must go before the dock folds, and back out to unfold.
    private static let foldThreshold: CGFloat = 14

    init(container: AppContainer, settings: SideDockSettings = .shared, openDashboard: @escaping () -> Void) {
        self.container = container
        self.settings = settings
        model.showsHandle = settings.isCollapsed
        cardHost = NSHostingView(rootView: AnyView(EmptyView()))

        let host = SideDockHostingView(rootView: AnyView(
            SideDockView(settings: settings, model: model)
                .environment(container.layout)
                .environment(container.dataStore)
        ))
        host.sizingOptions = []
        host.autoresizingMask = [.width, .height]
        panel.contentView = host
        // Liquid Glass is composited by the window server, so the window's own pixels under it stay clear,
        // and a clear window lets clicks fall through to whatever is behind it (on the desktop, that
        // sweeps every window aside). Saying `false` outright makes the dock take its own clicks.
        panel.ignoresMouseEvents = false
        panel.acceptsMouseMovedEvents = true

        cardHost.sizingOptions = [.intrinsicContentSize]
        cardHost.autoresizingMask = [.width, .height]
        cardPanel.contentView = cardHost
        cardPanel.ignoresMouseEvents = true
        cardPanel.level = .popUpMenu

        model.onOpenDashboard = { [weak self] in
            self?.hideCard(animated: false)
            openDashboard()
        }
        model.onSizeChange = { [weak self] size in
            self?.contentSize = size
            self?.hasMeasured = true
            self?.layout()
        }
        model.onHover = { [weak self] id in self?.hover(id) }
        model.onBeginDrag = { [weak self] kind in self?.beginDrag(kind) }

        screenObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.layout() }
        }

        observeSettings()
        AppLog.info(.statusItem, "Side dock ready (enabled: \(settings.isEnabled), edge: \(settings.edge.rawValue))")
    }

    private var reducesMotion: Bool { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }

    // MARK: Showing and placing

    private func observeSettings() {
        withObservationTracking {
            _ = settings.isEnabled
            _ = settings.edge
            _ = settings.position
            _ = settings.isCollapsed
        } onChange: { [weak self] in
            Task { @MainActor [weak self] in
                self?.observeSettings()
            }
        }
        if settings.isCollapsed || !settings.isEnabled { hideCard(animated: true) }
        if settings.isCollapsed != model.showsHandle { fold() }
        layout()
    }

    /// The screen with the menu bar, where the status item lives.
    private var screen: NSScreen? { NSScreen.screens.first ?? NSScreen.main }

    private func targetFrame(for size: CGSize, in area: NSRect) -> NSRect {
        let width = ceil(size.width)
        let height = min(ceil(size.height), area.height)
        let center = area.minY + area.height * settings.position
        let y = min(max(center - height / 2, area.minY), area.maxY - height)
        let x = settings.edge == .left ? area.minX : area.maxX - width
        return NSRect(x: x, y: y, width: width, height: height)
    }

    private func layout() {
        guard let screen else { return }
        guard settings.isEnabled else {
            hideDock()
            return
        }
        let area = screen.visibleFrame
        model.maxLength = area.height
        guard hasMeasured, !folding else { return }
        let frame = targetFrame(for: contentSize, in: area)

        guard panel.isVisible, !dockHiding else {
            showDock(at: frame)
            return
        }

        guard panel.frame != frame else { return }
        // Through the animator, so a new size replaces the slide-in still under way instead of losing to it.
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0
            panel.animator().setFrame(frame, display: true)
        }
    }

    /// Slides the dock in from its edge.
    private func showDock(at frame: NSRect) {
        dockHiding = false
        if !panel.isVisible {
            panel.alphaValue = 0
            panel.setFrame(offscreen(frame), display: false)
            panel.orderFrontRegardless()
        }
        guard !reducesMotion else {
            panel.setFrame(frame, display: true)
            panel.alphaValue = 1
            return
        }
        NSAnimationContext.runAnimationGroup { context in
            context.duration = SideDockMotion.duration
            context.timingFunction = CAMediaTimingFunction(controlPoints: 0.2, 0.9, 0.25, 1)
            panel.animator().setFrame(frame, display: true)
            panel.animator().alphaValue = 1
        }
    }

    /// Slides the dock back out past its edge, then takes it off screen.
    private func hideDock() {
        hideCard(animated: false)
        guard panel.isVisible, !dockHiding else { return }
        dockHiding = true
        let reduces = reducesMotion
        NSAnimationContext.runAnimationGroup { context in
            context.duration = reduces ? 0.12 : SideDockMotion.duration * 0.8
            context.timingFunction = CAMediaTimingFunction(name: .easeIn)
            if !reduces { panel.animator().setFrame(offscreen(panel.frame), display: true) }
            panel.animator().alphaValue = 0
        } completionHandler: { [weak self] in
            MainActor.assumeIsolated {
                guard let self, self.dockHiding else { return }
                self.panel.orderOut(nil)
                self.dockHiding = false
            }
        }
    }

    // MARK: Folding

    /// Folds the dock into its handle, or unfolds it: the dock slides out past the screen edge, swaps
    /// between rings and handle while out of sight, then slides back in at its new size.
    private func fold() {
        guard !folding, model.showsHandle != settings.isCollapsed else { return }
        guard panel.isVisible, !dockHiding, hasMeasured, !reducesMotion else {
            model.showsHandle = settings.isCollapsed
            return
        }
        folding = true
        hideCard(animated: false)
        NSAnimationContext.runAnimationGroup { context in
            context.duration = SideDockMotion.duration * 0.5
            context.timingFunction = CAMediaTimingFunction(controlPoints: 0.4, 0, 0.9, 0.5)
            panel.animator().setFrame(tucked(panel.frame), display: true)
            panel.animator().alphaValue = 0.4
        } completionHandler: { [weak self] in
            MainActor.assumeIsolated { self?.swapAndSlideIn() }
        }
    }

    private func swapAndSlideIn() {
        panel.alphaValue = 0
        model.showsHandle = settings.isCollapsed
        Task { @MainActor [weak self] in
            // A beat for the view to lay out and report its new size, out of sight.
            try? await Task.sleep(for: .milliseconds(40))
            guard let self, let screen = self.screen else { return }
            let frame = self.targetFrame(for: self.contentSize, in: screen.visibleFrame)
            self.panel.setFrame(self.tucked(frame), display: true)
            self.panel.alphaValue = 0.4
            NSAnimationContext.runAnimationGroup { context in
                context.duration = SideDockMotion.duration * 0.85
                context.timingFunction = CAMediaTimingFunction(controlPoints: 0.2, 0.9, 0.25, 1)
                self.panel.animator().setFrame(frame, display: true)
                self.panel.animator().alphaValue = 1
            } completionHandler: { [weak self] in
                MainActor.assumeIsolated {
                    guard let self else { return }
                    self.folding = false
                    // The setting may have flipped again mid-fold, as it does during an edge drag.
                    if self.model.showsHandle != self.settings.isCollapsed { self.fold() } else { self.layout() }
                }
            }
        }
    }

    /// The frame slid all the way past the screen edge.
    private func tucked(_ frame: NSRect) -> NSRect {
        frame.offsetBy(dx: settings.edge == .left ? -frame.width : frame.width, dy: 0)
    }

    private func offscreen(_ frame: NSRect) -> NSRect {
        frame.offsetBy(dx: settings.edge == .left ? -frame.width * 0.7 : frame.width * 0.7, dy: 0)
    }

    // MARK: Hover card

    private func hover(_ id: String?) {
        guard drag == nil, !folding, !model.showsHandle else { return }
        hoverTask?.cancel()
        let cardShowing = cardPanel.isVisible && !cardHiding
        hoverTask = Task { [weak self] in
            // A short settle before showing, so sweeping the pointer across the dock doesn't flash every
            // card, and before hiding, so moving between rings keeps the card up and glides it instead.
            try? await Task.sleep(for: .milliseconds(id == nil ? 140 : (cardShowing ? 30 : 90)))
            guard !Task.isCancelled, let self else { return }
            if let id { self.showCard(for: id) } else { self.hideCard(animated: true) }
        }
    }

    private func showCard(for id: String) {
        let switching = cardPanel.isVisible && !cardHiding
        guard hoveredID != id || !switching else { return }
        hoveredID = id
        cardHiding = false
        cardHost.rootView = AnyView(
            SideDockCard(accountID: id) { [weak self] size in
                guard let self, size != self.cardSize else { return }
                self.cardSize = size
                if let frame = self.cardFrame() { self.cardPanel.setFrame(frame, display: true) }
            }
            .environment(container.layout)
            .environment(container.dataStore)
            .reduceAnimationsWhenRequested()
        )
        cardHost.layoutSubtreeIfNeeded()
        let fitting = cardHost.fittingSize
        if fitting.width > 0, fitting.height > 0 { cardSize = fitting }
        guard let target = cardFrame() else { return }

        if switching {
            // Glide from ring to ring instead of blinking.
            NSAnimationContext.runAnimationGroup { context in
                context.duration = reducesMotion ? 0 : 0.22
                context.timingFunction = CAMediaTimingFunction(controlPoints: 0.25, 0.8, 0.3, 1)
                cardPanel.animator().setFrame(target, display: true)
                cardPanel.animator().alphaValue = 1
            }
            return
        }
        let nudge: CGFloat = reducesMotion ? 0 : (settings.edge == .left ? -8 : 8)
        if !cardPanel.isVisible { cardPanel.alphaValue = 0 }
        cardPanel.setFrame(target.offsetBy(dx: nudge, dy: 0), display: true)
        cardPanel.orderFrontRegardless()
        NSAnimationContext.runAnimationGroup { context in
            context.duration = reducesMotion ? 0.1 : 0.24
            context.timingFunction = CAMediaTimingFunction(controlPoints: 0.2, 0.9, 0.25, 1)
            cardPanel.animator().setFrame(target, display: true)
            cardPanel.animator().alphaValue = 1
        }
    }

    private func cardFrame() -> NSRect? {
        guard let id = hoveredID, let ring = model.ringFrames[id], let screen else { return nil }
        let area = screen.visibleFrame
        // SwiftUI's global frame is in the window's flipped coordinates.
        let ringMidY = panel.frame.maxY - ring.midY
        let gap: CGFloat = 18 - SideDockMotion.shadowRoom
        let x = settings.edge == .left
            ? panel.frame.minX + ring.maxX + gap
            : panel.frame.minX + ring.minX - gap - cardSize.width
        let y = min(max(ringMidY - cardSize.height / 2, area.minY), area.maxY - cardSize.height)
        return NSRect(x: x, y: y, width: cardSize.width, height: cardSize.height)
    }

    private func hideCard(animated: Bool) {
        hoverTask?.cancel()
        hoveredID = nil
        guard cardPanel.isVisible else { return }
        guard animated, !reducesMotion else {
            cardHiding = false
            cardPanel.orderOut(nil)
            return
        }
        cardHiding = true
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.16
            context.timingFunction = CAMediaTimingFunction(name: .easeIn)
            cardPanel.animator().alphaValue = 0
        } completionHandler: { [weak self] in
            MainActor.assumeIsolated {
                guard let self, self.cardHiding else { return }
                self.cardPanel.orderOut(nil)
                self.cardHiding = false
            }
        }
    }

    // MARK: Dragging

    /// Follows the pointer from `NSEvent` until the button comes up. The window moves and its views come
    /// and go under a drag, which would skew or end a gesture's own translation.
    private func beginDrag(_ kind: SideDockModel.Drag) {
        guard drag == nil else { return }
        hideCard(animated: false)
        drag = (kind, NSEvent.mouseLocation, settings.position, settings.ringSize, settings.isCollapsed)
        dragMonitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDragged, .leftMouseUp]) { [weak self] event in
            let ended = event.type == .leftMouseUp
            MainActor.assumeIsolated { self?.followDrag(ended: ended) }
            return event
        }
    }

    private func followDrag(ended: Bool) {
        defer {
            if ended {
                drag = nil
                if let dragMonitor { NSEvent.removeMonitor(dragMonitor) }
                dragMonitor = nil
            }
        }
        guard var current = drag, let screen else { return }
        let mouse = NSEvent.mouseLocation
        // Away from the screen edge is positive, whichever edge the dock is on.
        let outward = (mouse.x - current.mouse.x) * (settings.edge == .left ? 1 : -1)
        let upward = mouse.y - current.mouse.y

        if current.kind == .undecided {
            guard max(abs(outward), abs(upward)) >= 4 else { return }
            current.kind = abs(outward) > abs(upward) ? .edge : .move
            drag = current
        }

        switch current.kind {
        case .move, .undecided:
            settings.position = min(max(current.position + upward / screen.visibleFrame.height, 0), 1)
        case .edge:
            resize(outward: outward, from: current)
        }
    }

    /// Maps how far the inner edge moved to a ring size, folding the dock past the smallest size and
    /// unfolding it when the handle is pulled back out.
    private func resize(outward: CGFloat, from start: DragStart) {
        let range = SideDockSettings.ringSizeRange
        let threshold = Self.foldThreshold
        if start.wasCollapsed {
            guard outward > threshold else {
                settings.isCollapsed = true
                return
            }
            settings.ringSize = min(range.lowerBound + (outward - threshold) / Self.widthPerRingPoint, range.upperBound).rounded()
            settings.isCollapsed = false
        } else {
            let target = start.ringSize + outward / Self.widthPerRingPoint
            if target < range.lowerBound - threshold / Self.widthPerRingPoint {
                settings.isCollapsed = true
            } else {
                settings.isCollapsed = false
                settings.ringSize = min(max(target, range.lowerBound), range.upperBound).rounded()
            }
        }
    }
}
