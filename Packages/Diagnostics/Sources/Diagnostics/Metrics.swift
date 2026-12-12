// SPDX-License-Identifier: MPL-2.0
import Foundation

/// A MetricKit histogram, with bucket bounds in base units (seconds for times).
public struct Histogram: Sendable, Hashable, Codable {
    public struct Bucket: Sendable, Hashable, Codable {
        public var start: Double
        public var end: Double
        public var count: Int
    }

    public var buckets: [Bucket]

    public init(buckets: [Bucket]) { self.buckets = buckets.sorted { $0.start < $1.start } }

    init?(json: JSONValue?, unit: (String?) -> Double? = MetricKitFormats.seconds) {
        guard let values = json?["histogramValue"] else { return nil }
        let entries = values.object.map { Array($0.values) } ?? values.array ?? []
        let buckets = entries.compactMap { b -> Bucket? in
            guard let start = unit(b["bucketStart"]?.string), let end = unit(b["bucketEnd"]?.string) else { return nil }
            return Bucket(start: start, end: end, count: b["bucketCount"]?.int ?? 0)
        }
        guard !buckets.isEmpty else { return nil }
        self.init(buckets: buckets)
    }

    public var total: Int { buckets.reduce(0) { $0 + $1.count } }

    /// The value below which `fraction` of the samples fall, interpolated inside its bucket.
    public func percentile(_ fraction: Double) -> Double? {
        let total = total
        guard total > 0 else { return nil }
        let target = fraction * Double(total)
        var seen = 0.0
        for b in buckets where b.count > 0 {
            if seen + Double(b.count) >= target {
                let within = (target - seen) / Double(b.count)
                return b.start + (b.end - b.start) * within
            }
            seen += Double(b.count)
        }
        return buckets.last?.end
    }
}

/// A signpost interval's numbers for the day (`MXSignpostMetric`), from the intervals the app
/// marks with `Signposts`.
public struct SignpostMetric: Sendable, Hashable, Codable {
    public var name: String
    public var category: String
    public var count: Int
    public var durations: Histogram?
    public var averageMemoryBytes: Double?
    public var cpuTime: Double?
    public var logicalWritesBytes: Double?
    public var hitchTimeRatio: Double?
}

/// One day's `MXMetricPayload`, reduced to what the Problem reports screen shows: launch and
/// resume times, hangs, memory, CPU, scroll hitches, how the app ended in the foreground and
/// background, and our signpost intervals. The whole payload stays in `raw`.
public struct MetricSummary: Sendable, Hashable, Codable {
    public var timeStampBegin: Date?
    public var timeStampEnd: Date?
    public var appVersion: String?
    public var appBuild: String?
    public var osVersion: String?
    public var deviceType: String?
    public var timeToFirstDraw: Histogram?
    public var resumeTime: Histogram?
    public var hangTime: Histogram?
    public var peakMemoryBytes: Double?
    public var cumulativeCPUTime: Double?
    /// Milliseconds of hitches per second of scrolling.
    public var scrollHitchTimeRatio: Double?
    /// Exit counts by MetricKit's key, such as `cumulativeMemoryResourceLimitExitCount`.
    public var foregroundExits: [String: Int]
    public var backgroundExits: [String: Int]
    public var signposts: [SignpostMetric]
    public var raw: JSONValue

    public init?(jsonData: Data) {
        guard let json = JSONValue.parse(jsonData) else { return nil }
        self.init(json: json)
    }

    public init?(json: JSONValue) {
        guard json.object != nil else { return nil }
        raw = json
        timeStampBegin = MetricKitFormats.date(json["timeStampBegin"]?.string)
        timeStampEnd = MetricKitFormats.date(json["timeStampEnd"]?.string)
        let meta = json["metaData"]
        appVersion = json["appVersion"]?.string ?? meta?["appVersion"]?.string
        appBuild = meta?["appBuildVersion"]?.string
        osVersion = meta?["osVersion"]?.string
        deviceType = meta?["deviceType"]?.string
        let launch = json["applicationLaunchMetrics"]
        timeToFirstDraw = Histogram(json: launch?["histogrammedTimeToFirstDrawKey"])
        resumeTime = Histogram(json: launch?["histogrammedResumeTime"])
        hangTime = Histogram(json: json["applicationResponsivenessMetrics"]?["histogrammedAppHangTime"])
        peakMemoryBytes = MetricKitFormats.bytes(json["memoryMetrics"]?["peakMemoryUsage"]?.string)
        cumulativeCPUTime = MetricKitFormats.seconds(json["cpuMetrics"]?["cumulativeCPUTime"]?.string)
        scrollHitchTimeRatio = MetricKitFormats.measurement(json["animationMetrics"]?["scrollHitchTimeRatio"]?.string)?.0
        func counts(_ j: JSONValue?) -> [String: Int] {
            (j?.object ?? [:]).compactMapValues { $0.int }
        }
        let exits = json["applicationExitMetrics"]
        foregroundExits = counts(exits?["foregroundExitData"])
        backgroundExits = counts(exits?["backgroundExitData"])
        signposts = (json["signpostMetrics"]?.array ?? []).compactMap { s in
            guard let name = s["signpostName"]?.string else { return nil }
            let data = s["signpostIntervalData"]
            return SignpostMetric(
                name: name, category: s["signpostCategory"]?.string ?? "", count: s["totalSignpostCount"]?.int ?? 0,
                durations: Histogram(json: data?["histogrammedSignpostDurations"]),
                averageMemoryBytes: MetricKitFormats.bytes(data?["signpostAverageMemory"]?.string),
                cpuTime: MetricKitFormats.seconds(data?["signpostCumulativeCPUTime"]?.string),
                logicalWritesBytes: MetricKitFormats.bytes(data?["signpostCumulativeLogicalWrites"]?.string),
                hitchTimeRatio: MetricKitFormats.measurement(data?["signpostCumulativeHitchTimeRatio"]?.string)?.0)
        }
    }

    /// Foreground exits that weren't the person closing the app.
    public var abnormalForegroundExits: Int {
        foregroundExits.filter { !$0.key.lowercased().contains("normal") || $0.key.lowercased().contains("abnormal") }
            .values.reduce(0, +)
    }
}
