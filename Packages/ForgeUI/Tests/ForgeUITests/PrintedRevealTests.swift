// SPDX-License-Identifier: AGPL-3.0-only
import CoreGraphics
import Foundation
@testable import ForgeUI
import Testing

/// The printed mark's bundled toolpath, and the walk that plays it (forge
/// `docs/research/printed-icon.md`, "Check (forge-ios)").
@Suite struct PrintedRevealTests {
    private func bundledToolpath() throws -> PrintToolpath {
        let url = try #require(PrintedMarkArtwork.resources.url(forResource: "toolpath", withExtension: "json"))
        return try JSONDecoder().decode(PrintToolpath.self, from: Data(contentsOf: url))
    }

    @Test func bundledToolpathDecodes() throws {
        let toolpath = try bundledToolpath()
        #expect(toolpath.canvas == CGSize(width: 1024, height: 1024))
        #expect((20...60).contains(toolpath.layers.count), "\(toolpath.layers.count) layers")
        #expect(toolpath.sparkOrigin != nil)
        #expect(toolpath.length > 0)
        for (index, layer) in toolpath.layers.enumerated() {
            #expect(layer.top < layer.bottom, "layer \(index) is upside down")
            #expect(!layer.segments.isEmpty, "layer \(index) is empty")
            if index > 0 {
                #expect(layer.bottom <= toolpath.layers[index - 1].top + 0.001, "layer \(index) isn't above the one before")
            }
        }
    }

    @Test func packageLoadsTheSameToolpath() throws {
        let toolpath = try bundledToolpath()
        let artwork = PrintedMarkArtwork()
        #expect(artwork.toolpath == toolpath)
        #expect(artwork.anvil != nil && artwork.glow != nil && artwork.reflection != nil && artwork.spark != nil)
    }

    /// The nozzle lays every bead at one speed: between two moments on the same bead it covers
    /// the same distance in the same time, whatever the bead, the order or the subject.
    @Test(arguments: PrintKnobs.Order.allCases)
    func nozzleSpeedIsConstant(order: PrintKnobs.Order) throws {
        let walk = PrintWalk(try bundledToolpath(), order: order)
        let steps = 4000
        let step = 1 / Double(steps)
        var speeds: [Double] = []
        for index in 0..<steps {
            let a = walk.state(at: Double(index) * step), b = walk.state(at: Double(index + 1) * step)
            // Only pairs on the same bead: travel moves and bead ends are another speed.
            guard let x0 = a.partial, let x1 = b.partial, a.complete == b.complete else { continue }
            speeds.append(abs(x1 - x0) / step)
        }
        #expect(speeds.count > steps / 2)
        let expected = walk.length
        for speed in speeds {
            #expect(abs(speed - expected) < expected * 1e-6)
        }
    }

    /// The nozzle never jumps: between two close moments it moves no farther than travel allows.
    @Test(arguments: PrintKnobs.Order.allCases)
    func nozzleNeverJumps(order: PrintKnobs.Order) throws {
        let walk = PrintWalk(try bundledToolpath(), order: order)
        let step = 1 / 4000.0
        var previous = walk.state(at: 0).nozzle
        for index in 1...4000 {
            let nozzle = walk.state(at: Double(index) * step).nozzle
            let moved = ((nozzle.x - previous.x) * (nozzle.x - previous.x) + (nozzle.y - previous.y) * (nozzle.y - previous.y)).squareRoot()
            #expect(moved <= walk.length * step * PrintWalk.travelSpeed + 0.001)
            previous = nozzle
        }
    }

    @Test func walkLaysEveryBeadOnce() throws {
        let toolpath = try bundledToolpath()
        let walk = PrintWalk(toolpath, order: .byLayer)
        #expect(walk.moves.count == toolpath.layers.reduce(0) { $0 + $1.segments.count })
        #expect(walk.state(at: 0).complete == 0)
        #expect(walk.state(at: 1).complete == walk.moves.count)
        #expect(walk.moves.first?.layer == 0)
    }

    @Test func timelineEndsAtRestAndPhasesInOrder() {
        let knobs = PrintKnobs.mark
        #expect(knobs.totalDuration() > knobs.duration)
        #expect(knobs.totalDuration(endsAsTile: true) > knobs.totalDuration())
        #expect(knobs.phase(at: 0) == .printing)
        #expect(knobs.phase(at: 0.99) == .finishing)
        #expect(knobs.phase(at: 1) == .done)
        #expect(knobs.printed(at: 1) == 1)
        let timeline = PrintTimeline(knobs)
        let rest = timeline.moment(at: timeline.total)
        #expect(rest.done)
        #expect(rest.settle == 1)
        #expect(abs(rest.sparkScale - 1) < 1e-9)
    }
}
