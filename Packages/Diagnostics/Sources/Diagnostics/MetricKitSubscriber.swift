// SPDX-License-Identifier: MPL-2.0
#if canImport(MetricKit)
import Foundation
import MetricKit

/// Receives MetricKit's payloads and hands their JSON on. Registering is one call into
/// MetricKit and nothing else: no file is touched and nothing is decoded until a payload
/// arrives, which MetricKit does on a background queue, so `start()` can go first thing at
/// launch without costing the launch anything.
///
/// MetricKit only collects on a real device: crashes and hangs arrive at the next launch,
/// metrics once a day. In the simulator, Xcode's Debug › Simulate MetricKit Payloads sends
/// test payloads to a running app.
public final class MetricKitSubscriber: NSObject, MXMetricManagerSubscriber, @unchecked Sendable {
    // Immutable after init; MetricKit calls the delegate methods on its own queue.
    private let onDiagnostics: @Sendable (Data) -> Void
    private let onMetrics: @Sendable (Data) -> Void

    public init(onDiagnostics: @escaping @Sendable (Data) -> Void, onMetrics: @escaping @Sendable (Data) -> Void) {
        self.onDiagnostics = onDiagnostics
        self.onMetrics = onMetrics
    }

    /// Subscribes, then (at utility priority) hands on the payloads MetricKit kept from before,
    /// which the store sees again and keeps once.
    public func start() {
        MXMetricManager.shared.add(self)
        Task.detached(priority: .utility) { [self] in
            let manager = MXMetricManager.shared
            for payload in manager.pastDiagnosticPayloads { onDiagnostics(payload.jsonRepresentation()) }
            for payload in manager.pastPayloads { onMetrics(payload.jsonRepresentation()) }
        }
    }

    public func stop() {
        MXMetricManager.shared.remove(self)
    }

    public func didReceive(_ payloads: [MXDiagnosticPayload]) {
        for payload in payloads { onDiagnostics(payload.jsonRepresentation()) }
    }

    #if !os(macOS)
    public func didReceive(_ payloads: [MXMetricPayload]) {
        for payload in payloads { onMetrics(payload.jsonRepresentation()) }
    }
    #endif
}
#endif
