import Foundation
import Observation

/// The side dock's saved choices: whether it shows, which screen edge it hugs, where along that edge it
/// sits, whether it is folded to its handle, and how big its rings are.
@MainActor
@Observable
final class SideDockSettings {
    static let shared = SideDockSettings()

    enum Edge: String, CaseIterable, Identifiable {
        case left, right
        var id: String { rawValue }
        var label: String { self == .left ? "Left" : "Right" }
    }

    static let ringSizeRange: ClosedRange<Double> = 24...64
    static let defaultRingSize: Double = 34

    private enum Key {
        static let isEnabled = "sideDock.isEnabled"
        static let edge = "sideDock.edge"
        static let position = "sideDock.position"
        static let isCollapsed = "sideDock.isCollapsed"
        static let ringSize = "sideDock.ringSize"
    }

    @ObservationIgnored private let defaults: UserDefaults

    var isEnabled: Bool { didSet { defaults.set(isEnabled, forKey: Key.isEnabled) } }
    var edge: Edge { didSet { defaults.set(edge.rawValue, forKey: Key.edge) } }
    /// Where the dock's center sits along the edge: 0 is the bottom of the usable area, 1 the top.
    var position: Double { didSet { defaults.set(position, forKey: Key.position) } }
    var isCollapsed: Bool { didSet { defaults.set(isCollapsed, forKey: Key.isCollapsed) } }
    var ringSize: Double { didSet { defaults.set(ringSize, forKey: Key.ringSize) } }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        isEnabled = defaults.bool(forKey: Key.isEnabled, default: true)
        edge = defaults.enumValue(forKey: Key.edge, default: .right)
        position = (defaults.object(forKey: Key.position) as? Double).map { min(max($0, 0), 1) } ?? 0.5
        isCollapsed = defaults.bool(forKey: Key.isCollapsed, default: false)
        let size = defaults.object(forKey: Key.ringSize) as? Double ?? Self.defaultRingSize
        ringSize = min(max(size, Self.ringSizeRange.lowerBound), Self.ringSizeRange.upperBound)
    }
}
