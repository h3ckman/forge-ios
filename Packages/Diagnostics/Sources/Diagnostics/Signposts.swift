// SPDX-License-Identifier: MPL-2.0
import Foundation
#if canImport(MetricKit)
import MetricKit
import os
#endif

/// Marks the app's own intervals once for both Instruments and MetricKit: `mxSignpost` writes
/// an ordinary signpost (Instruments, `xctrace`, `XCTOSSignpostMetric` see it) on a log
/// handle MetricKit watches, so each day's metrics carry the interval's count, duration
/// histogram, CPU, memory and writes (`SignpostMetric`).
///
/// The names are the dotted `area.stage` names of forge's `spec/trace-names.md` (D-54). When
/// PerfKit's `PerfTrace` lands, this becomes its MetricKit sink and these calls become
/// `Tracer` spans; the names stay. Where MetricKit isn't available (Linux), every call does
/// nothing.
public enum Signposts {
    /// The areas, each its own MetricKit log category.
    public enum Area: String, Sendable, CaseIterable {
        case launch, slicing, profiles, printer, catalogue
    }

    /// An open interval; `end()` closes it. Ending twice ends once.
    public struct Interval: Sendable {
        #if canImport(MetricKit)
        fileprivate let name: StaticString
        fileprivate let area: Area
        fileprivate let id: OSSignpostID
        #endif

        public func end() {
            #if canImport(MetricKit)
            mxSignpost(.end, log: Signposts.log(area), name: name, signpostID: id)
            #endif
        }
    }

    public static func begin(_ name: StaticString, _ area: Area) -> Interval {
        #if canImport(MetricKit)
        let log = log(area)
        let id = OSSignpostID(log: log)
        mxSignpost(.begin, log: log, name: name, signpostID: id)
        return Interval(name: name, area: area, id: id)
        #else
        return Interval()
        #endif
    }

    /// Runs `operation` inside the interval, ending it however `operation` ends.
    public static func interval<T>(_ name: StaticString, _ area: Area, isolation: isolated (any Actor)? = #isolation,
                                   _ operation: () async throws -> T) async rethrows -> T {
        let interval = begin(name, area)
        defer { interval.end() }
        return try await operation()
    }

    /// A moment, such as "launch.first_frame".
    public static func event(_ name: StaticString, _ area: Area) {
        #if canImport(MetricKit)
        mxSignpost(.event, log: log(area), name: name)
        #endif
    }

    #if canImport(MetricKit)
    private static let logs: [Area: OSLog] = Dictionary(uniqueKeysWithValues: Area.allCases.map {
        ($0, MXMetricManager.makeLogHandle(category: $0.rawValue))
    })

    fileprivate static func log(_ area: Area) -> OSLog { logs[area]! }
    #endif
}
