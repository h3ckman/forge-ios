// SPDX-License-Identifier: MPL-2.0
import Foundation

/// What kind of problem MetricKit reported.
public enum DiagnosticKind: String, Sendable, Hashable, Codable, CaseIterable {
    /// The app quit unexpectedly.
    case crash
    /// The main thread stopped responding.
    case hang
    /// The app used too much CPU over a while.
    case cpuException
    /// The app wrote too much to storage in a day.
    case diskWriteException
    /// The app took too long to launch.
    case appLaunch

    /// The payload key MetricKit lists these under.
    var payloadKey: String {
        switch self {
        case .crash: "crashDiagnostics"
        case .hang: "hangDiagnostics"
        case .cpuException: "cpuExceptionDiagnostics"
        case .diskWriteException: "diskWriteExceptionDiagnostics"
        case .appLaunch: "appLaunchDiagnostics"
        }
    }
}

/// The metadata every diagnostic carries. All optional: fields come and go between OS
/// versions (`isTestFlightApp`, `lowPowerModeEnabled`, `pid` arrived in iOS 17,
/// `bundleIdentifier` later), and simulated payloads leave some out.
public struct DiagnosticMetadata: Sendable, Hashable, Codable {
    public var appVersion: String?
    public var appBuild: String?
    public var bundleIdentifier: String?
    public var osVersion: String?
    public var deviceType: String?
    public var platformArchitecture: String?
    public var regionFormat: String?
    public var isTestFlightApp: Bool?
    public var lowPowerModeEnabled: Bool?
    public var pid: Int?

    public init(appVersion: String? = nil, appBuild: String? = nil, bundleIdentifier: String? = nil,
                osVersion: String? = nil, deviceType: String? = nil, platformArchitecture: String? = nil,
                regionFormat: String? = nil, isTestFlightApp: Bool? = nil, lowPowerModeEnabled: Bool? = nil, pid: Int? = nil) {
        self.appVersion = appVersion
        self.appBuild = appBuild
        self.bundleIdentifier = bundleIdentifier
        self.osVersion = osVersion
        self.deviceType = deviceType
        self.platformArchitecture = platformArchitecture
        self.regionFormat = regionFormat
        self.isTestFlightApp = isTestFlightApp
        self.lowPowerModeEnabled = lowPowerModeEnabled
        self.pid = pid
    }

    init(json: JSONValue?) {
        appVersion = json?["appVersion"]?.string
        appBuild = json?["appBuildVersion"]?.string
        bundleIdentifier = json?["bundleIdentifier"]?.string
        osVersion = json?["osVersion"]?.string
        deviceType = json?["deviceType"]?.string
        platformArchitecture = json?["platformArchitecture"]?.string
        regionFormat = json?["regionFormat"]?.string
        isTestFlightApp = json?["isTestFlightApp"]?.bool
        lowPowerModeEnabled = json?["lowPowerModeEnabled"]?.bool
        pid = json?["pid"]?.int
    }

    /// iOS 14 and 15, and macOS 12, wrote load addresses where frame offsets belong.
    public var writesLoadAddressAsOffset: Bool {
        guard let os = osVersion else { return false }
        return ["iPhone OS 14", "iPhone OS 15", "iOS 14", "iOS 15", "iPadOS 14", "iPadOS 15", "macOS 12", "Mac OS X 12"]
            .contains { os.hasPrefix($0) }
    }
}

/// An Objective-C exception's reason (iOS 17 and later), when an uncaught `NSException`
/// ended the app.
public struct ExceptionReason: Sendable, Hashable, Codable {
    public var name: String?
    public var type: String?
    public var className: String?
    public var composedMessage: String?

    public init(name: String? = nil, type: String? = nil, className: String? = nil, composedMessage: String? = nil) {
        self.name = name
        self.type = type
        self.className = className
        self.composedMessage = composedMessage
    }

    init?(json: JSONValue?) {
        guard let json, json.object != nil else { return nil }
        name = json["exceptionName"]?.string
        type = json["exceptionType"]?.string
        className = json["className"]?.string
        composedMessage = json["composedMessage"]?.string
    }
}

/// One crash, hang, CPU or disk-write exception, or slow launch, with its call-stack tree and
/// the JSON it came from.
public struct Diagnostic: Sendable, Hashable, Codable {
    public var kind: DiagnosticKind
    public var version: String?
    public var metadata: DiagnosticMetadata
    public var callStackTree: CallStackTree

    // Crashes
    public var exceptionType: Int?
    public var exceptionCode: Int?
    public var signal: Int?
    public var terminationReason: String?
    public var virtualMemoryRegionInfo: String?
    public var exceptionReason: ExceptionReason?

    /// Seconds: how long a hang lasted, or a launch took.
    public var duration: Double?
    /// Seconds of CPU time, and the seconds over which it was sampled (CPU exceptions).
    public var cpuTime: Double?
    public var sampledTime: Double?
    /// Bytes written (disk-write exceptions).
    public var bytesWritten: Double?

    /// This diagnostic's own JSON object, whole, unknown fields included.
    public var raw: JSONValue

    public init(kind: DiagnosticKind, version: String? = nil, metadata: DiagnosticMetadata = .init(),
                callStackTree: CallStackTree = .init(callStacks: []), exceptionType: Int? = nil,
                exceptionCode: Int? = nil, signal: Int? = nil, terminationReason: String? = nil,
                virtualMemoryRegionInfo: String? = nil, exceptionReason: ExceptionReason? = nil,
                duration: Double? = nil, cpuTime: Double? = nil, sampledTime: Double? = nil,
                bytesWritten: Double? = nil, raw: JSONValue = .object([:])) {
        self.kind = kind
        self.version = version
        self.metadata = metadata
        self.callStackTree = callStackTree
        self.exceptionType = exceptionType
        self.exceptionCode = exceptionCode
        self.signal = signal
        self.terminationReason = terminationReason
        self.virtualMemoryRegionInfo = virtualMemoryRegionInfo
        self.exceptionReason = exceptionReason
        self.duration = duration
        self.cpuTime = cpuTime
        self.sampledTime = sampledTime
        self.bytesWritten = bytesWritten
        self.raw = raw
    }

    /// Reads one diagnostic; `nil` only if `json` isn't an object.
    public init?(kind: DiagnosticKind, json: JSONValue) {
        guard json.object != nil else { return nil }
        let meta = json["diagnosticMetaData"]
        self.init(kind: kind, version: json["version"]?.string, metadata: DiagnosticMetadata(json: meta),
                  callStackTree: CallStackTree(json: json["callStackTree"]), raw: json)
        exceptionType = meta?["exceptionType"]?.int
        exceptionCode = meta?["exceptionCode"]?.int
        signal = meta?["signal"]?.int
        terminationReason = meta?["terminationReason"]?.string
        virtualMemoryRegionInfo = meta?["virtualMemoryRegionInfo"]?.string
        exceptionReason = ExceptionReason(json: meta?["exceptionReason"])
        switch kind {
        case .hang: duration = MetricKitFormats.seconds(meta?["hangDuration"]?.string)
        case .appLaunch: duration = MetricKitFormats.seconds(meta?["launchDuration"]?.string)
        case .cpuException:
            cpuTime = MetricKitFormats.seconds(meta?["totalCPUTime"]?.string)
            sampledTime = MetricKitFormats.seconds(meta?["totalSampledTime"]?.string)
        case .diskWriteException: bytesWritten = MetricKitFormats.bytes(meta?["writesCaused"]?.string)
        case .crash: break
        }
    }

    public var isSimulated: Bool { callStackTree.isSimulated }

    /// The frames to read first: the blamed thread's stack, innermost first, or the hottest
    /// path of a merged tree.
    public var topFrames: [Frame] { callStackTree.attributedStack?.heaviestPath ?? [] }

    /// The frame offset as symbolication needs it, allowing for this report's OS.
    public func offset(of frame: Frame) -> UInt64? {
        frame.offset(loadAddressQuirk: metadata.writesLoadAddressAsOffset)
    }
}

/// One `MXDiagnosticPayload`: the diagnostics MetricKit delivered together. Decoding never
/// fails as a whole: a diagnostic that can't be read is counted in `skipped` and the rest
/// still come through.
public struct DiagnosticPayload: Sendable, Hashable {
    public var timeStampBegin: Date?
    public var timeStampEnd: Date?
    public var diagnostics: [Diagnostic]
    public var skipped: Int
    public var raw: JSONValue

    /// Reads `MXDiagnosticPayload.jsonRepresentation()`; `nil` only if the data isn't a JSON
    /// object.
    public init?(jsonData: Data) {
        guard let json = JSONValue.parse(jsonData) else { return nil }
        self.init(json: json)
    }

    public init?(json: JSONValue) {
        guard json.object != nil else { return nil }
        raw = json
        timeStampBegin = MetricKitFormats.date(json["timeStampBegin"]?.string)
        timeStampEnd = MetricKitFormats.date(json["timeStampEnd"]?.string)
        var diagnostics: [Diagnostic] = []
        var skipped = 0
        for kind in DiagnosticKind.allCases {
            guard let list = json[kind.payloadKey] else { continue }
            for entry in list.array ?? [list] {
                if let d = Diagnostic(kind: kind, json: entry) { diagnostics.append(d) } else { skipped += 1 }
            }
        }
        self.diagnostics = diagnostics
        self.skipped = skipped
    }

    public var isSimulated: Bool { !diagnostics.isEmpty && diagnostics.allSatisfy(\.isSimulated) }
}
