import SwiftUI

/// What the side dock's window and its view share while it is on screen: the room the screen leaves,
/// where each ring sits, and the hover, click, and drag events the window acts on.
@MainActor
@Observable
final class SideDockModel {
    enum Drag { case move, edge, undecided }

    /// The longest the dock may run along its edge before its rings wrap into another column.
    var maxLength: CGFloat = 600
    /// Whether the handle shows instead of the rings. Follows `SideDockSettings.isCollapsed`, but only
    /// while the window has slid out past the screen edge, so the swap is never seen.
    var showsHandle = false

    @ObservationIgnored var ringFrames: [String: CGRect] = [:]
    @ObservationIgnored var onSizeChange: (CGSize) -> Void = { _ in }
    @ObservationIgnored var onHover: (String?) -> Void = { _ in }
    @ObservationIgnored var onOpenDashboard: () -> Void = {}
    /// Starts a drag the window then follows with the pointer until the button comes up, even when the
    /// view that started it goes away (the dock folding into its handle mid-drag).
    @ObservationIgnored var onBeginDrag: (Drag) -> Void = { _ in }
}

/// The dock's motion, shared by sliding in and out, folding, and the hover card.
enum SideDockMotion {
    static let duration: TimeInterval = 0.38
    /// Most columns the rings wrap into before the last one scrolls.
    static let maxColumns = 4
    /// Room around the glass so its shadow and morph aren't cut off by the window's edge.
    static let shadowRoom: CGFloat = 10
}

/// One account's most used limit, as the dock draws it.
struct SideDockReading {
    let fraction: Double?
    let severity: WidgetData.MeterSeverity
    let text: String

    init(_ account: DashboardAccount) {
        let bounded = account.lines.map(\.data).filter { $0.hasData && $0.isBounded }
        guard let worst = bounded.max(by: { (1 - $0.remainingFraction) < (1 - $1.remainingFraction) }) else {
            fraction = nil
            severity = .normal
            text = account.lines.first.map { $0.data.hasData ? $0.data.menuBarValue : WidgetData.noDataValue } ?? WidgetData.noDataValue
            return
        }
        let used = 1 - worst.remainingFraction
        fraction = used
        severity = worst.severity
        text = "\(Int((used * 100).rounded()))%"
    }
}

struct SideDockView: View {
    @Environment(WidgetDataStore.self) private var dataStore
    @Environment(LayoutStore.self) private var layout
    @Bindable var settings: SideDockSettings
    let model: SideDockModel
    @Namespace private var glass
    @State private var edgeHovered = false

    private var ringSize: CGFloat { CGFloat(settings.ringSize) }
    private var labelSize: CGFloat { max(9, ringSize * 0.27) }
    private var cellHeight: CGFloat { ringSize + labelSize + 6 }
    private var spacing: CGFloat { max(8, ringSize * 0.3) }
    private var width: CGFloat { ringSize + max(16, ringSize * 0.45) }
    /// Everything in the expanded dock but its rings: the grabber, the fold button, their padding, and
    /// the shadow room above and below.
    private static let chromeHeight: CGFloat = 30 + 6 + 6 + 12 + SideDockMotion.shadowRoom * 2 + 8
    private static let handleSize = CGSize(width: 14, height: 64)

    private var isLeft: Bool { settings.edge == .left }
    /// The side of the dock that faces the screen, where the resize edge sits.
    private var innerEdge: Edge.Set { isLeft ? .trailing : .leading }

    var body: some View {
        SideDockGlassContainer {
            if model.showsHandle {
                collapsedHandle
            } else {
                expanded
            }
        }
        .padding(innerEdge, SideDockMotion.shadowRoom)
        .padding(.vertical, SideDockMotion.shadowRoom)
        .fixedSize()
        .onGeometryChange(for: CGSize.self, of: { $0.size }) { model.onSizeChange($0) }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: isLeft ? .leading : .trailing)
        .reduceAnimationsWhenRequested()
    }

    private var accounts: [DashboardAccount] {
        dataStore.accounts(in: layout.displayGroups)
    }

    private func edgeShape(radius: CGFloat) -> UnevenRoundedRectangle {
        isLeft
            ? UnevenRoundedRectangle(topLeadingRadius: 0, bottomLeadingRadius: 0, bottomTrailingRadius: radius, topTrailingRadius: radius, style: .continuous)
            : UnevenRoundedRectangle(topLeadingRadius: radius, bottomLeadingRadius: radius, bottomTrailingRadius: 0, topTrailingRadius: 0, style: .continuous)
    }

    // MARK: Expanded

    /// The rings, wrapped into as many columns as the screen's height needs. The first column hugs the
    /// screen edge and the rest open toward the middle, each read top to bottom in the user's order.
    private func columns(_ accounts: [DashboardAccount]) -> [[DashboardAccount]] {
        let room = max(cellHeight, model.maxLength - Self.chromeHeight)
        let fit = max(1, Int((room + spacing) / (cellHeight + spacing)))
        let count = max(accounts.count, 1)
        let columnCount = min(Int((Double(count) / Double(fit)).rounded(.up)), SideDockMotion.maxColumns)
        // Balanced, so the columns end level instead of leaving a short last one.
        let perColumn = Int((Double(count) / Double(columnCount)).rounded(.up))
        return stride(from: 0, to: accounts.count, by: perColumn).map { Array(accounts[$0..<min($0 + perColumn, accounts.count)]) }
    }

    private var expanded: some View {
        let accounts = accounts
        let columns = columns(accounts)
        let room = max(cellHeight, model.maxLength - Self.chromeHeight)
        let ordered = isLeft ? columns : columns.reversed()
        return VStack(spacing: 6) {
            topBar
            HStack(alignment: .top, spacing: spacing * 0.6) {
                if accounts.isEmpty { rings([]) }
                ForEach(Array(ordered.enumerated()), id: \.offset) { _, column in
                    let height = CGFloat(column.count) * cellHeight + CGFloat(max(column.count - 1, 0)) * spacing
                    if height > room {
                        // Past the most columns, the last one scrolls rather than run off the screen.
                        ScrollView(.vertical) { rings(column) }
                            .scrollIndicators(.never)
                            .frame(height: room)
                    } else {
                        rings(column)
                    }
                }
            }
            .padding(.horizontal, max(1, columns.count) > 1 ? (width - ringSize) / 2 : 0)
        }
        .padding(.top, 6)
        .padding(.bottom, 12)
        .frame(minWidth: width)
        .sideDockGlass(edgeShape(radius: min(width / 2, 22)), id: "dock", in: glass)
        .overlay(alignment: isLeft ? .trailing : .leading) { resizeEdge }
    }

    private func rings(_ accounts: [DashboardAccount]) -> some View {
        VStack(spacing: spacing) {
            if accounts.isEmpty {
                Image(systemName: "plus.circle")
                    .font(.system(size: ringSize * 0.6, weight: .light))
                    .foregroundStyle(.secondary)
                    .frame(width: ringSize, height: cellHeight)
                    .contentShape(Rectangle())
                    .onTapGesture { model.onOpenDashboard() }
            }
            ForEach(accounts) { account in
                SideDockRing(account: account, size: ringSize, labelSize: labelSize)
                    .frame(height: cellHeight)
                    .contentShape(Rectangle())
                    .onGeometryChange(for: CGRect.self, of: { $0.frame(in: .global) }) { model.ringFrames[account.id] = $0 }
                    .onHover { inside in model.onHover(inside ? account.id : nil) }
                    .onTapGesture { model.onOpenDashboard() }
            }
        }
        .frame(maxWidth: .infinity)
    }

    private var topBar: some View {
        VStack(spacing: 2) {
            Capsule()
                .fill(.tertiary)
                .frame(width: 18, height: 4)
                .frame(width: width, height: 12)
                .contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 1).onChanged { _ in model.onBeginDrag(.move) })
                .pointerStyle(.grabIdle)
                .accessibilityLabel("Move Side Dock")
            Button {
                settings.isCollapsed = true
            } label: {
                Image(systemName: isLeft ? "chevron.left" : "chevron.right")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(.secondary)
                    .frame(width: 24, height: 16)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Collapse Side Dock")
        }
    }

    /// The dock's inner edge: drag it away from the screen edge to grow the rings, toward it to shrink
    /// them, and past the smallest size to fold the dock into its handle.
    private var resizeEdge: some View {
        Color.clear
            .frame(width: 12)
            .overlay {
                Capsule()
                    .fill(.secondary)
                    .frame(width: 4, height: 36)
                    .opacity(edgeHovered ? 1 : 0)
                    .scaleEffect(y: edgeHovered ? 1 : 0.5)
                    .animation(.smooth(duration: 0.2), value: edgeHovered)
            }
            .contentShape(Rectangle())
            .onHover { edgeHovered = $0 }
            .pointerStyle(.columnResize)
            .gesture(DragGesture(minimumDistance: 1).onChanged { _ in model.onBeginDrag(.edge) })
            .accessibilityLabel("Resize Side Dock")
    }

    // MARK: Collapsed

    private var collapsedHandle: some View {
        let severities = accounts.map { SideDockReading($0).severity }
        let severity: WidgetData.MeterSeverity = severities.contains(.critical) ? .critical : severities.contains(.warning) ? .warning : .normal
        return VStack(spacing: 6) {
            Image(systemName: isLeft ? "chevron.right" : "chevron.left")
                .font(.system(size: 9, weight: .bold))
                .foregroundStyle(.secondary)
            Circle()
                .fill(severity == .normal ? AnyShapeStyle(.tertiary) : AnyShapeStyle(SideDockRing.color(severity)))
                .frame(width: 5, height: 5)
        }
        .frame(width: Self.handleSize.width, height: Self.handleSize.height)
        .sideDockGlass(edgeShape(radius: 7), id: "dock", in: glass)
        .contentShape(Rectangle())
        .onTapGesture { settings.isCollapsed = false }
        .gesture(DragGesture(minimumDistance: 3).onChanged { _ in model.onBeginDrag(.undecided) })
        .pointerStyle(.columnResize)
        .accessibilityLabel("Expand Side Dock")
        .accessibilityAddTraits(.isButton)
    }
}

// MARK: Glass

/// Groups the dock's glass so the bar and its handle morph into each other on macOS 26 and later.
struct SideDockGlassContainer<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        if #available(macOS 26.0, *) {
            GlassEffectContainer { content }
        } else {
            content
        }
    }
}

extension View {
    /// The system's Liquid Glass on macOS 26 and later; the closest system material before it.
    @ViewBuilder
    func sideDockGlass(_ shape: some Shape, id: String? = nil, in namespace: Namespace.ID? = nil) -> some View {
        if #available(macOS 26.0, *) {
            if let id, let namespace {
                glassEffect(.regular, in: shape).glassEffectID(id, in: namespace)
            } else {
                glassEffect(.regular, in: shape)
            }
        } else {
            background(.regularMaterial, in: shape)
        }
    }
}

// MARK: Ring

/// One account as a ring: how much of its tightest limit is used, with the provider's mark inside.
struct SideDockRing: View {
    let account: DashboardAccount
    let size: CGFloat
    let labelSize: CGFloat

    var body: some View {
        let reading = SideDockReading(account)
        let lineWidth = max(2.5, size * 0.1)
        VStack(spacing: 3) {
            ZStack {
                Circle()
                    .stroke(Color.primary.opacity(0.12), lineWidth: lineWidth)
                if let fraction = reading.fraction {
                    Circle()
                        .trim(from: 0, to: max(0.001, fraction))
                        .stroke(Self.color(reading.severity), style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .animation(.smooth, value: fraction)
                }
                AccountIcon(provider: account.provider, side: size * 0.56, inset: 0.1)
            }
            .padding(lineWidth / 2)
            .frame(width: size, height: size)
            Text(reading.text)
                .font(.system(size: labelSize, weight: .medium))
                .monospacedDigit()
                .foregroundStyle(.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .contentTransition(.numericText())
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(account.provider.displayName) \(reading.text) used")
    }

    static func color(_ severity: WidgetData.MeterSeverity) -> Color {
        switch severity {
        case .normal: Color(nsColor: .systemGreen)
        case .warning: Color(nsColor: .systemOrange)
        case .critical: Color(nsColor: .systemRed)
        }
    }
}

// MARK: Hover card

/// The card beside a hovered ring: every limit of the account, its bar, and when it resets.
struct SideDockCard: View {
    @Environment(WidgetDataStore.self) private var dataStore
    @Environment(LayoutStore.self) private var layout
    let accountID: String
    var onSizeChange: (CGSize) -> Void = { _ in }

    static let width: CGFloat = 260

    var body: some View {
        Group {
            if let account = dataStore.accounts(in: layout.displayGroups).first(where: { $0.id == accountID }) {
                card(account)
            }
        }
        .padding(SideDockMotion.shadowRoom)
        .fixedSize()
        .onGeometryChange(for: CGSize.self, of: { $0.size }) { onSizeChange($0) }
    }

    private func card(_ account: DashboardAccount) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                AccountIcon(provider: account.provider, side: 18)
                Text(account.provider.accountName)
                    .font(.system(size: 13, weight: .semibold))
                    .lineLimit(1)
            }
            if account.lines.isEmpty {
                Text(WidgetData.noDataDetail).font(.system(size: 11)).foregroundStyle(.secondary)
            }
            ForEach(account.lines) { line in
                row(line.data.dashboardRow())
            }
        }
        .padding(14)
        .frame(width: Self.width, alignment: .leading)
        .sideDockGlass(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    @ViewBuilder
    private func row(_ model: DashboardRowModel) -> some View {
        switch model.mark {
        case .bar(let fill, let severity, let value, let reset, _):
            VStack(alignment: .leading, spacing: 5) {
                HStack(alignment: .firstTextBaseline) {
                    Text(model.label).font(.system(size: 11, weight: .medium))
                    Spacer(minLength: 8)
                    if let reset {
                        Text("Resets \(reset)").font(.system(size: 10)).foregroundStyle(.secondary)
                    }
                }
                GeometryReader { proxy in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color.primary.opacity(0.12))
                        Capsule().fill(SideDockRing.color(severity))
                            .frame(width: max(proxy.size.height, proxy.size.width * fill))
                            .opacity(fill > 0 ? 1 : 0)
                    }
                }
                .frame(height: 6)
                Text(value)
                    .font(.system(size: 11, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(SideDockRing.color(severity))
            }
        case .value(let text, let detail, let severity):
            HStack(alignment: .firstTextBaseline) {
                Text(model.label).font(.system(size: 11, weight: .medium))
                Spacer(minLength: 8)
                Text(detail.map { "\(text) · \($0)" } ?? text)
                    .font(.system(size: 11, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(SideDockRing.color(severity))
            }
        }
    }
}
