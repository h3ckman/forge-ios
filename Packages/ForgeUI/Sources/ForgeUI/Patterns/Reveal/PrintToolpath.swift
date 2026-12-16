// SPDX-License-Identifier: AGPL-3.0-only
import CoreGraphics
import Foundation
import SwiftUI

/// The path a printed reveal draws its subject along: layers from the bottom up, each holding
/// the solid runs of its middle row, alternating direction (serpentine), as a slicer samples a
/// layer at mid-height. The format is forge `spec/printed-toolpath.schema.json`; the icon's is
/// made at build time by forge `tools/icons/motion.py`, any other subject's at run time from
/// its picture (`init(slicing:pixelsPerPoint:layerHeight:)`).
public struct PrintToolpath: Sendable, Equatable {
    /// One bead, laid from `from` to `to` along x (`to < from` when the nozzle runs right to left).
    public struct Segment: Sendable, Equatable {
        public var from: Double
        public var to: Double

        public init(from: Double, to: Double) {
            self.from = from
            self.to = to
        }

        public var length: Double { abs(to - from) }
        var minX: Double { min(from, to) }
        var maxX: Double { max(from, to) }
        var midX: Double { (from + to) / 2 }
    }

    public struct Layer: Sendable, Equatable {
        /// The layer covers `top ..< bottom`, y down.
        public var top: Double
        public var bottom: Double
        public var segments: [Segment]

        public init(top: Double, bottom: Double, segments: [Segment]) {
            self.top = top
            self.bottom = bottom
            self.segments = segments
        }
    }

    /// The space the coordinates are in: the icon's 1024 px canvas, or a subject's size in points.
    public var canvas: CGSize
    public var layerHeight: Double
    /// Where the icon's spark bursts from; nil for other subjects.
    public var sparkOrigin: CGPoint?
    /// Bottom to top.
    public var layers: [Layer]
    /// Where one part ends and the next begins, left to right: the x of each empty column after
    /// ink, from the segments. Printing by object prints each part in turn.
    public let breaks: [Double]

    public init(canvas: CGSize, layerHeight: Double, sparkOrigin: CGPoint? = nil, layers: [Layer]) {
        self.canvas = canvas
        self.layerHeight = layerHeight
        self.sparkOrigin = sparkOrigin
        self.layers = layers
        breaks = Self.breaks(in: layers)
    }

    /// The total length of the beads; the nozzle covers it at a constant speed.
    public var length: Double { layers.reduce(0) { $0 + $1.segments.reduce(0) { $0 + $1.length } } }

    /// Which part a segment belongs to, 0 at the left.
    func part(of segment: Segment) -> Int {
        breaks.firstIndex { segment.midX < $0 } ?? breaks.count
    }

    private static func breaks(in layers: [Layer]) -> [Double] {
        let spans = layers.flatMap(\.segments).map { ($0.minX, $0.maxX) }.sorted { $0.0 < $1.0 }
        var breaks: [Double] = []
        var reach = -Double.infinity
        for (start, end) in spans {
            if reach > -.infinity, start > reach { breaks.append((reach + start) / 2) }
            reach = max(reach, end)
        }
        return breaks
    }
}

// MARK: - Decoding the build-time file

extension PrintToolpath: Decodable {
    private enum CodingKeys: String, CodingKey { case format, canvas, layerHeight, sparkOrigin, layers }
    private struct FileLayer: Decodable { let top: Double; let bottom: Double; let segments: [[Double]] }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let format = try container.decode(Int.self, forKey: .format)
        guard format == 1 else {
            throw DecodingError.dataCorruptedError(forKey: .format, in: container, debugDescription: "Unknown toolpath format \(format)")
        }
        let side = try container.decode(Double.self, forKey: .canvas)
        let origin = try container.decodeIfPresent([Double].self, forKey: .sparkOrigin)
        let layers = try container.decode([FileLayer].self, forKey: .layers).map { layer in
            Layer(top: layer.top, bottom: layer.bottom, segments: try layer.segments.map { pair in
                guard pair.count == 2 else {
                    throw DecodingError.dataCorruptedError(forKey: .layers, in: container, debugDescription: "A segment is [from, to]")
                }
                return Segment(from: pair[0], to: pair[1])
            })
        }
        self.init(canvas: CGSize(width: side, height: side),
                  layerHeight: try container.decode(Double.self, forKey: .layerHeight),
                  sparkOrigin: origin.flatMap { $0.count == 2 ? CGPoint(x: $0[0], y: $0[1]) : nil },
                  layers: layers)
    }
}

// MARK: - Slicing a picture at run time

/// A subject's coverage: one byte a pixel, row 0 at the top; above 50% is the subject.
struct AlphaMask: Sendable {
    let width: Int
    let height: Int
    let alpha: [UInt8]

    init(width: Int, height: Int, alpha: [UInt8]) {
        self.width = width
        self.height = height
        self.alpha = alpha
    }

    init?(_ image: CGImage) {
        let width = image.width, height = image.height
        guard width > 0, height > 0 else { return nil }
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        let drawn = pixels.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8,
                                          bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(),
                                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            // A bitmap context's memory starts with the image's top row.
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        guard drawn else { return nil }
        self.init(width: width, height: height, alpha: stride(from: 3, to: pixels.count, by: 4).map { pixels[$0] })
    }

    func solid(_ x: Int, _ y: Int) -> Bool {
        x >= 0 && y >= 0 && x < width && y < height && alpha[y * width + x] > 128
    }

    /// The first and last rows with any of the subject, or nil when it's empty.
    var rows: ClosedRange<Int>? {
        var first: Int?, last = 0
        for y in 0..<height where alpha[(y * width)..<((y + 1) * width)].contains(where: { $0 > 128 }) {
            if first == nil { first = y }
            last = y
        }
        return first.map { $0...last }
    }
}

extension PrintToolpath {
    /// Slices a subject's picture: layers `layerHeight` points high, sampled at their middle
    /// row, in points. Runs of 2 px or less are antialiasing and left out. Nil when the picture
    /// is empty.
    init?(slicing mask: AlphaMask, pixelsPerPoint scale: Double, layerHeight: Double) {
        guard let rows = mask.rows, scale > 0, layerHeight > 0 else { return nil }
        let top = Double(rows.lowerBound) / scale
        var bottom = Double(rows.upperBound + 1) / scale
        var layers: [Layer] = []
        while bottom > top + 0.001 {
            let layerTop = max(top, bottom - layerHeight)
            let row = min(mask.height - 1, Int((layerTop + bottom) / 2 * scale))
            var segments: [Segment] = []
            var x = 0
            while x < mask.width {
                guard mask.solid(x, row) else { x += 1; continue }
                let start = x
                while x < mask.width, mask.solid(x, row) { x += 1 }
                if x - start > 2 { segments.append(Segment(from: Double(start) / scale, to: Double(x) / scale)) }
            }
            if layers.count.isMultiple(of: 2) == false {
                segments = segments.reversed().map { Segment(from: $0.to, to: $0.from) }
            }
            layers.append(Layer(top: layerTop, bottom: bottom, segments: segments))
            bottom = layerTop
        }
        self.init(canvas: CGSize(width: Double(mask.width) / scale, height: Double(mask.height) / scale),
                  layerHeight: layerHeight, layers: layers)
    }
}

// MARK: - Walking it at a constant speed

/// One bead along the toolpath, in printing order.
struct PrintMove: Sendable, Equatable {
    let layer: Int
    let part: Int
    let segment: PrintToolpath.Segment
    let top: Double
    let bottom: Double
}

/// Where the print is at a fraction of its time: the nozzle lays the beads at one constant
/// speed, as a printer does, and travels between them in straight lines at `travelSpeed` times
/// that speed, so it never jumps.
struct PrintWalk: Sendable, Equatable {
    /// Travel moves run this many times faster than printing ones, as a printer's do.
    static let travelSpeed = 4.0

    let moves: [PrintMove]
    /// Where each move's travel starts, in the walk's time units (printing distance).
    private let travels: [Double]
    /// Where each move's bead starts, in the same units.
    private let starts: [Double]
    /// The whole walk: the beads' length plus the travel between them, scaled by `travelSpeed`.
    let length: Double

    init(_ toolpath: PrintToolpath, order: PrintKnobs.Order) {
        var moves: [PrintMove] = []
        for (index, layer) in toolpath.layers.enumerated() {
            for segment in layer.segments where segment.length > 0 {
                moves.append(PrintMove(layer: index, part: order == .byObject ? toolpath.part(of: segment) : 0,
                                       segment: segment, top: layer.top, bottom: layer.bottom))
            }
        }
        if order == .byObject {
            // Stable: within a part, the layers keep their order and their serpentine.
            moves = moves.enumerated().sorted { ($0.element.part, $0.offset) < ($1.element.part, $1.offset) }.map(\.element)
        }
        var travels: [Double] = [], starts: [Double] = []
        var time = 0.0
        for (index, move) in moves.enumerated() {
            travels.append(time)
            if index > 0 { time += Self.distance(from: moves[index - 1].end, to: move.start) / Self.travelSpeed }
            starts.append(time)
            time += move.segment.length
        }
        self.moves = moves
        self.travels = travels
        self.starts = starts
        length = time
    }

    private static func distance(from a: CGPoint, to b: CGPoint) -> Double {
        ((a.x - b.x) * (a.x - b.x) + (a.y - b.y) * (a.y - b.y)).squareRoot()
    }

    /// The print at `fraction` (0 to 1) of its time.
    func state(at fraction: Double) -> PrintState {
        guard !moves.isEmpty else { return PrintState(complete: 0, partial: nil, nozzle: .zero, current: nil) }
        let time = min(max(fraction, 0), 1) * length
        if time >= length {
            let last = moves[moves.count - 1]
            return PrintState(complete: moves.count, partial: nil, nozzle: last.end, current: last)
        }
        // The last move whose travel starts at or before the time.
        var low = 0, high = moves.count - 1
        while low < high {
            let middle = (low + high + 1) / 2
            if travels[middle] <= time { low = middle } else { high = middle - 1 }
        }
        let move = moves[low]
        if time < starts[low], low > 0 {
            // Travelling to the move, nothing laid.
            let from = moves[low - 1].end, to = move.start
            let share = (time - travels[low]) / (starts[low] - travels[low])
            return PrintState(complete: low, partial: nil,
                              nozzle: CGPoint(x: from.x + (to.x - from.x) * share, y: from.y + (to.y - from.y) * share),
                              current: move)
        }
        let along = max(0, time - starts[low])
        let x = move.segment.from + (move.segment.to > move.segment.from ? along : -along)
        return PrintState(complete: low, partial: x, nozzle: CGPoint(x: x, y: move.top), current: move)
    }
}

extension PrintMove {
    /// Where the nozzle starts and ends the bead: on its top edge, where the plastic leaves it.
    var start: CGPoint { CGPoint(x: segment.from, y: top) }
    var end: CGPoint { CGPoint(x: segment.to, y: top) }
}

struct PrintState: Sendable, Equatable {
    /// The moves laid in full.
    let complete: Int
    /// How far the move being laid has got, along x; nil when none is part-laid.
    let partial: Double?
    /// The nozzle's tip: the top of the bead being laid.
    let nozzle: CGPoint
    let current: PrintMove?
}

// MARK: - Tracing the outline

extension AlphaMask {
    /// The subject's contours, outer and inner, simplified to within `tolerance` pixels and
    /// ordered left to right, scaled to points. Moore-neighbour tracing, then Douglas–Peucker.
    func outline(pixelsPerPoint scale: Double, tolerance: Double = 1) -> Path {
        var visited = [Bool](repeating: false, count: width * height)
        var contours: [[CGPoint]] = []
        let minimum = max(8, (width + height) / 64)
        for y in 0..<height {
            for x in 0..<width where solid(x, y) && !solid(x - 1, y) && !visited[y * width + x] {
                let contour = trace(fromX: x, y: y, visited: &visited)
                guard contour.count >= minimum else { continue }
                // Split the closed loop so Douglas–Peucker has two distinct ends.
                let half = contour.count / 2
                contours.append(Array(Self.simplify(Array(contour[0...half]), tolerance).dropLast())
                                + Self.simplify(Array(contour[half...]), tolerance))
            }
        }
        var path = Path()
        for contour in contours.sorted(by: { ($0.map(\.x).min() ?? 0) < ($1.map(\.x).min() ?? 0) }) {
            path.addLines(contour.map { CGPoint(x: $0.x / scale, y: $0.y / scale) })
            path.closeSubpath()
        }
        return path
    }

    private func trace(fromX startX: Int, y startY: Int, visited: inout [Bool]) -> [CGPoint] {
        let directions = [(1, 0), (1, 1), (0, 1), (-1, 1), (-1, 0), (-1, -1), (0, -1), (1, -1)]
        var points = [CGPoint(x: startX, y: startY)]
        var x = startX, y = startY, back = 4
        visited[y * width + x] = true
        repeat {
            var found = false
            for turn in 1...8 {
                let direction = (back + turn) % 8
                let nx = x + directions[direction].0, ny = y + directions[direction].1
                if solid(nx, ny) {
                    x = nx
                    y = ny
                    back = (direction + 4) % 8
                    visited[y * width + x] = true
                    points.append(CGPoint(x: x, y: y))
                    found = true
                    break
                }
            }
            if !found { break }
        } while !(x == startX && y == startY) && points.count < width * height
        return points
    }

    private static func simplify(_ points: [CGPoint], _ tolerance: Double) -> [CGPoint] {
        guard points.count > 2, let first = points.first, let last = points.last else { return points }
        let dx = last.x - first.x, dy = last.y - first.y
        let length = max(1e-9, (dx * dx + dy * dy).squareRoot())
        var farthest = 0.0, index = 0
        for i in 1..<(points.count - 1) {
            let distance = abs(dy * points[i].x - dx * points[i].y + last.x * first.y - last.y * first.x) / length
            if distance > farthest {
                farthest = distance
                index = i
            }
        }
        guard farthest > tolerance else { return [first, last] }
        return Array(simplify(Array(points[0...index]), tolerance).dropLast()) + simplify(Array(points[index...]), tolerance)
    }
}
