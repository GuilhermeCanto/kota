import Foundation

@MainActor
protocol TelemetrySink: AnyObject {
    func capture(_ event: String, _ properties: [String: Any])
    func flush()
}

/// Kota sends no telemetry. The recorder still runs its daily bookkeeping, but every event ends here.
@MainActor
final class NoTelemetrySink: TelemetrySink {
    func capture(_ event: String, _ properties: [String: Any]) {}
    func flush() {}
}
