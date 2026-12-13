// SPDX-License-Identifier: MPL-2.0
import Foundation
import simd

/// How the depth mesh looks (docs/plans/create-camera.md, E1): a light wireframe over what
/// ARKit has seen, fading with distance; dots only on the object in focus, so its outline and
/// box read first; nothing where nothing has been seen yet.
public struct DepthOverlayStyle: Sendable, Equatable {
    /// Bands of distance from the camera, nearest first: up to `maxDistance` meters, drawn at
    /// `opacity`. Beyond the last band nothing is drawn.
    public struct Band: Sendable, Equatable {
        public var maxDistance: Float
        public var opacity: Float
    }

    public var bands: [Band]
    /// The dots' opacity on the object in focus.
    public var dotOpacity: Float
    /// The dots' size, meters.
    public var dotSize: Float
    /// How far outside the object's box still counts as on it.
    public var objectMargin: Float

    public static let standard = DepthOverlayStyle(
        bands: [Band(maxDistance: 0.6, opacity: 0.5), Band(maxDistance: 1.2, opacity: 0.3), Band(maxDistance: 2.5, opacity: 0.12)],
        dotOpacity: 0.8, dotSize: 0.002, objectMargin: 0.01
    )

    /// The band an edge at `distance` meters falls in, nearest first; `nil` beyond the last.
    public func band(forDistance distance: Float) -> Int? {
        bands.firstIndex { distance <= $0.maxDistance }
    }

    /// The opacity at `distance`: the band's.
    public func opacity(atDistance distance: Float) -> Float {
        band(forDistance: distance).map { bands[$0].opacity } ?? 0
    }
}

/// The lines and dots to draw for one piece of the scene mesh, seen from one place.
public struct DepthOverlayLines: Sendable, Equatable {
    /// Per band, nearest first: pairs of vertex indices, one pair per edge.
    public var bands: [[UInt32]]
    /// Vertices on the object in focus, drawn as dots.
    public var dots: [SIMD3<Float>]

    public var edgeCount: Int { bands.reduce(0) { $0 + $1.count / 2 } }

    /// Builds them from a triangle mesh (world positions). Only faces turned towards `eye`
    /// draw edges, so the far side of things doesn't show through; an edge is drawn once, in
    /// the band of its middle's distance. Vertices inside the object's box become dots.
    public static func build(vertices: [SIMD3<Float>], faces: [SIMD3<UInt32>], eye: SIMD3<Float>,
                             object: ObjectBox?, style: DepthOverlayStyle = .standard) -> DepthOverlayLines {
        var onObject = [Bool](repeating: false, count: vertices.count)
        var dots: [SIMD3<Float>] = []
        if let object {
            for (i, v) in vertices.enumerated() where object.contains(v, margin: style.objectMargin) {
                onObject[i] = true
                dots.append(v)
            }
        }
        var bands = [[UInt32]](repeating: [], count: style.bands.count)
        var seen = Set<UInt64>()
        seen.reserveCapacity(faces.count * 2)
        for face in faces {
            let (a, b, c) = (Int(face.x), Int(face.y), Int(face.z))
            guard a < vertices.count, b < vertices.count, c < vertices.count else { continue }
            let (pa, pb, pc) = (vertices[a], vertices[b], vertices[c])
            let normal = simd_cross(pb - pa, pc - pa)
            guard simd_dot(normal, eye - pa) > 0 else { continue }
            for (i, j) in [(face.x, face.y), (face.y, face.z), (face.z, face.x)] {
                if onObject[Int(i)] || onObject[Int(j)] { continue }
                let key = UInt64(min(i, j)) << 32 | UInt64(max(i, j))
                guard seen.insert(key).inserted else { continue }
                let middle = (vertices[Int(i)] + vertices[Int(j)]) / 2
                guard let band = style.band(forDistance: simd_distance(middle, eye)) else { continue }
                bands[band].append(i)
                bands[band].append(j)
            }
        }
        return DepthOverlayLines(bands: bands, dots: dots)
    }
}

/// Watches the frame rate: the mesh goes in full screen when it stays under the floor
/// (30 fps), and comes back only once it's comfortably over it, so it doesn't blink.
public struct FrameRateGate: Sendable, Equatable {
    public var floor: Double
    public var recovery: Double
    /// Seconds of frames averaged.
    public var window: TimeInterval
    public private(set) var isLow = false
    private var timestamps: [TimeInterval] = []

    public init(floor: Double = 30, recovery: Double = 40, window: TimeInterval = 1) {
        self.floor = floor
        self.recovery = recovery
        self.window = window
    }

    /// Frames a second over the last `window`, once a full window has passed.
    public var framesPerSecond: Double? {
        guard let first = timestamps.first, let last = timestamps.last, last - first >= window * 0.9 else { return nil }
        return Double(timestamps.count - 1) / (last - first)
    }

    public mutating func add(frameAt timestamp: TimeInterval) {
        timestamps.append(timestamp)
        while let first = timestamps.first, timestamp - first > window { timestamps.removeFirst() }
        guard let fps = framesPerSecond else { return }
        if isLow { isLow = fps < recovery } else { isLow = fps < floor }
    }
}

/// Time spent on the overlay per frame, against its budget (4 ms on an A17 Pro): what device
/// check D2 reads.
public struct OverlayBudget: Sendable, Equatable {
    public var budget: TimeInterval
    /// The average of the last `samples` frames, seconds.
    public private(set) var average: TimeInterval = 0
    public private(set) var worst: TimeInterval = 0
    private var recent: [TimeInterval] = []
    private let samples: Int

    public init(budget: TimeInterval = 0.004, samples: Int = 120) {
        self.budget = budget
        self.samples = samples
    }

    public mutating func add(_ seconds: TimeInterval) {
        recent.append(seconds)
        if recent.count > samples { recent.removeFirst() }
        average = recent.reduce(0, +) / Double(recent.count)
        worst = recent.max() ?? 0
    }

    public var isOver: Bool { average > budget }
}
