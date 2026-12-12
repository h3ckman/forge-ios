// SPDX-License-Identifier: MPL-2.0
import Foundation

/// MetricKit's call-stack tree: one stack per thread for crashes and hangs
/// (`callStackPerThread`), or one tree of samples merged across threads for CPU and disk-write
/// exceptions. Every field is optional because real reports leave each one out somewhere:
/// Apple's frames have no `binaryName` in some reports, simulated ones no `subFrames`, and
/// iOS 14 and 15 wrote the binary's load address where `offsetIntoBinaryTextSegment` belongs.
public struct CallStackTree: Sendable, Hashable, Codable {
    public var callStackPerThread: Bool?
    public var callStacks: [CallStack]

    public init(callStackPerThread: Bool? = nil, callStacks: [CallStack]) {
        self.callStackPerThread = callStackPerThread
        self.callStacks = callStacks
    }

    init(json: JSONValue?) {
        callStackPerThread = json?["callStackPerThread"]?.bool
        callStacks = (json?["callStacks"]?.array ?? []).map(CallStack.init(json:))
    }

    /// The thread the report blames: the one marked `threadAttributed`, else the first.
    public var attributedStack: CallStack? {
        callStacks.first { $0.threadAttributed == true } ?? callStacks.first
    }

    /// Whether this is Xcode's Debug › Simulate MetricKit Payloads output rather than a real
    /// report (its frames all name `testBinaryName`).
    public var isSimulated: Bool {
        let named = callStacks.flatMap(\.frames).compactMap(\.binaryName)
        return !named.isEmpty && named.allSatisfy { $0 == "testBinaryName" }
    }
}

public struct CallStack: Sendable, Hashable, Codable {
    public var threadAttributed: Bool?
    public var rootFrames: [Frame]

    public init(threadAttributed: Bool? = nil, rootFrames: [Frame]) {
        self.threadAttributed = threadAttributed
        self.rootFrames = rootFrames
    }

    init(json: JSONValue) {
        threadAttributed = json["threadAttributed"]?.bool
        rootFrames = (json["callStackRootFrames"]?.array ?? []).map(Frame.init(json:))
    }

    /// Every frame, depth first.
    public var frames: [Frame] { rootFrames.flatMap { [$0] + $0.descendants } }

    /// One path through the tree, from the first root: at each level the sub-frame with the
    /// most samples. In a crash or hang stack each frame has one sub-frame, so this is the stack
    /// itself, innermost frame first; in a merged tree it is the hottest path.
    public var heaviestPath: [Frame] {
        // `max(by:)` keeps the first of equals, so ties follow MetricKit's order.
        guard var frame = rootFrames.max(by: { ($0.sampleCount ?? 0) < ($1.sampleCount ?? 0) }) else { return [] }
        var path = [frame]
        while path.count < 512, let next = frame.subFrames.max(by: { ($0.sampleCount ?? 0) < ($1.sampleCount ?? 0) }) {
            frame = next
            path.append(frame)
        }
        return path
    }
}

public struct Frame: Sendable, Hashable, Codable {
    public var binaryUUID: UUID?
    public var binaryName: String?
    /// The frame's address in the process. Absent in some reports, and wider than `Int` in
    /// others, so it is optional and unsigned.
    public var address: UInt64?
    /// What MetricKit wrote as `offsetIntoBinaryTextSegment`; see `offset(loadAddressQuirk:)`.
    public var offsetIntoBinaryTextSegment: UInt64?
    public var sampleCount: Int?
    public var subFrames: [Frame]

    public init(binaryUUID: UUID? = nil, binaryName: String? = nil, address: UInt64? = nil,
                offsetIntoBinaryTextSegment: UInt64? = nil, sampleCount: Int? = nil, subFrames: [Frame] = []) {
        self.binaryUUID = binaryUUID
        self.binaryName = binaryName
        self.address = address
        self.offsetIntoBinaryTextSegment = offsetIntoBinaryTextSegment
        self.sampleCount = sampleCount
        self.subFrames = subFrames
    }

    init(json: JSONValue) {
        binaryUUID = json["binaryUUID"]?.string.flatMap(UUID.init(uuidString:))
        binaryName = json["binaryName"]?.string
        address = json["address"]?.uint64
        offsetIntoBinaryTextSegment = json["offsetIntoBinaryTextSegment"]?.uint64
        sampleCount = json["sampleCount"]?.int
        subFrames = (json["subFrames"]?.array ?? []).map(Frame.init(json:))
    }

    public var descendants: [Frame] { subFrames.flatMap { [$0] + $0.descendants } }

    /// The offset of the frame from the start of its binary's `__TEXT` segment, which with the
    /// binary's UUID is what symbolication needs. iOS 14 and 15 (and macOS 12) wrote the load
    /// address in `offsetIntoBinaryTextSegment` instead; `loadAddressQuirk` says the report
    /// comes from one of those, and a value too large to be an offset into one binary (above
    /// 4 GiB and within 2 GiB below the address) is read as a load address whatever the OS.
    public func offset(loadAddressQuirk: Bool = false) -> UInt64? {
        guard let value = offsetIntoBinaryTextSegment else { return nil }
        guard let address else { return value }
        let looksLikeLoadAddress = value > 0x1_0000_0000 && value <= address && address - value < 0x8000_0000
        if (loadAddressQuirk || looksLikeLoadAddress), value <= address { return address - value }
        return value
    }
}
