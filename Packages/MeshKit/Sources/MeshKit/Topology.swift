// SPDX-License-Identifier: MPL-2.0
import Foundation

/// An undirected edge, smaller index first.
struct EdgeKey: Hashable {
    let lo: Int
    let hi: Int
    init(_ a: Int, _ b: Int) {
        lo = Swift.min(a, b)
        hi = Swift.max(a, b)
    }
}

/// What a slicer needs to know about a mesh's surface.
public struct MeshHealth: Hashable, Sendable, Codable {
    /// Edges used by one face only: the rims of holes.
    public var boundaryEdges: Int
    /// Edges used by three or more faces.
    public var nonManifoldEdges: Int
    /// Edges whose two faces run the same way (one of them is inside out).
    public var misorientedEdges: Int
    public var components: Int

    /// Closed, manifold and consistently oriented: a solid a slicer can fill.
    public var isWatertight: Bool { boundaryEdges == 0 && nonManifoldEdges == 0 && misorientedEdges == 0 }
}

extension Mesh {
    /// Faces on each undirected edge.
    func edgeFaces() -> [EdgeKey: [Int]] {
        var map: [EdgeKey: [Int]] = [:]
        map.reserveCapacity(faces.count * 2)
        for (i, f) in faces.enumerated() {
            for (u, v) in f.edges { map[EdgeKey(u, v), default: []].append(i) }
        }
        return map
    }

    public var health: MeshHealth {
        var directed: [EdgeKey: (forward: Int, backward: Int)] = [:]
        directed.reserveCapacity(faces.count * 2)
        for f in faces {
            for (u, v) in f.edges {
                let key = EdgeKey(u, v)
                var entry = directed[key] ?? (0, 0)
                if u < v { entry.forward += 1 } else { entry.backward += 1 }
                directed[key] = entry
            }
        }
        var health = MeshHealth(boundaryEdges: 0, nonManifoldEdges: 0, misorientedEdges: 0, components: components().count)
        for (_, e) in directed {
            switch e.forward + e.backward {
            case 1: health.boundaryEdges += 1
            case 2: if e.forward != 1 { health.misorientedEdges += 1 }
            default: health.nonManifoldEdges += 1
            }
        }
        return health
    }

    /// Groups of faces connected through shared edges.
    public func components() -> [[Int]] {
        let edges = edgeFaces()
        var seen = [Bool](repeating: false, count: faces.count)
        var result: [[Int]] = []
        for start in faces.indices where !seen[start] {
            var group: [Int] = []
            var stack = [start]
            seen[start] = true
            while let f = stack.popLast() {
                group.append(f)
                for (u, v) in faces[f].edges {
                    for g in edges[EdgeKey(u, v)] ?? [] where !seen[g] {
                        seen[g] = true
                        stack.append(g)
                    }
                }
            }
            result.append(group)
        }
        return result
    }

    /// Closed loops of boundary edges, each in the order a face filling the hole would wind
    /// (the reverse of the neighbouring faces' edges). Chains that don't close are skipped.
    func boundaryLoops() -> [[Int]] {
        var count: [EdgeKey: Int] = [:]
        for f in faces { for (u, v) in f.edges { count[EdgeKey(u, v), default: 0] += 1 } }
        // A face's boundary edge u→v is walked v→u by the fill.
        var next: [Int: [Int]] = [:]
        for f in faces {
            for (u, v) in f.edges where count[EdgeKey(u, v)] == 1 {
                next[v, default: []].append(u)
            }
        }
        return Self.chainLoops(next)
    }

    /// Follows `next` links into closed loops, consuming each link once.
    static func chainLoops(_ links: [Int: [Int]]) -> [[Int]] {
        var next = links
        var loops: [[Int]] = []
        for start in next.keys.sorted() {
            while let first = next[start]?.first {
                var loop = [start]
                var current = first
                next[start]!.removeFirst()
                var closed = false
                while loop.count <= links.count + 1 {
                    if current == start {
                        closed = true
                        break
                    }
                    loop.append(current)
                    guard var outs = next[current], !outs.isEmpty else { break }
                    let following = outs.removeFirst()
                    next[current] = outs
                    current = following
                }
                if closed && loop.count >= 3 { loops.append(loop) }
            }
        }
        return loops
    }
}
