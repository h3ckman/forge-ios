// SPDX-License-Identifier: MPL-2.0
import Foundation

/// How many photos a scan wants (Apple's Object Capture guidance: 20 to 200 close-up photos
/// depending on the object, about 70 % overlap between neighbours; forge `docs/scanning.md`:
/// one photo per 15° on two or three rings). Advice only: Forge never refuses to build.
public enum PhotoRecommendation {
    /// Below this, reconstruction rarely works.
    public static let minimum = 20
    /// Two rings of about 24: a good model of a hand-sized object.
    public static let good = 50
    /// Three rings and a flipped pass: crisp detail.
    public static let detailed = 80

    public enum Level: Sendable, Equatable {
        case tooFew(missing: Int)
        case enough
        case good
        case detailed
    }

    public static func level(for count: Int) -> Level {
        switch count {
        case ..<minimum: .tooFew(missing: minimum - count)
        case ..<good: .enough
        case ..<detailed: .good
        default: .detailed
        }
    }
}

/// Which sides of the object the photos see, from where each camera stood (estimated by a
/// quick `PhotogrammetrySession` poses pass, or recorded by ARKit while shooting). Eight
/// 45° sides around the vertical axis, named from the first photo ("front"), plus the top.
public struct PhotoCoverage: Sendable, Equatable {
    public enum Side: Int, CaseIterable, Sendable, Hashable {
        case front, frontLeft, left, backLeft, back, backRight, right, frontRight, top
    }

    /// Photos per 45° side at eye level for about 70 % overlap (one per 15°).
    public static let perSide = 3
    /// Photos looking down from above.
    public static let topTarget = 4
    /// Cameras more than this far above the object's center (degrees) count as the top.
    public static let topElevation = 50.0

    public private(set) var counts: [Side: Int] = [:]
    public let photoCount: Int

    /// - Parameters:
    ///   - cameras: camera positions, Y up, in any one frame.
    ///   - center: the object's center; the middle of the cameras when not known.
    public init(cameras: [SIMD3<Double>], center: SIMD3<Double>? = nil) {
        photoCount = cameras.count
        guard let first = cameras.first else { return }
        let c = center ?? cameras.reduce(.zero, +) / Double(cameras.count)
        let d0 = first - c
        let start = atan2(d0.z, d0.x)
        for p in cameras {
            let d = p - c
            let flat = (d.x * d.x + d.z * d.z).squareRoot()
            let elevation = atan2(d.y, flat) * 180 / .pi
            if elevation > Self.topElevation || flat < 1e-9 {
                counts[.top, default: 0] += 1
                continue
            }
            // Counter-clockwise seen from above is towards the first camera's left.
            var turn = atan2(d.z, d.x) - start
            while turn < 0 { turn += 2 * .pi }
            let index = Int((turn / (.pi / 4)).rounded()) % 8
            counts[Side(rawValue: index)!, default: 0] += 1
        }
    }

    public func count(_ side: Side) -> Int { counts[side] ?? 0 }
    public func target(_ side: Side) -> Int { side == .top ? Self.topTarget : Self.perSide }

    /// 0…1 per side, for the ring.
    public func fill(_ side: Side) -> Double { min(1, Double(count(side)) / Double(target(side))) }

    /// A suggestion to fill a thin side.
    public struct Gap: Sendable, Equatable {
        public var side: Side
        public var missing: Int

        public init(side: Side, missing: Int) {
            self.side = side
            self.missing = missing
        }
    }

    /// Thin sides, the emptiest first; at most `limit`.
    public func gaps(limit: Int = 3) -> [Gap] {
        Side.allCases
            .map { Gap(side: $0, missing: max(0, target($0) - count($0))) }
            .filter { $0.missing > 0 }
            .sorted { $0.missing != $1.missing ? $0.missing > $1.missing : $0.side.rawValue < $1.side.rawValue }
            .prefix(limit)
            .map { $0 }
    }

    public var isComplete: Bool { gaps(limit: 1).isEmpty }
}
