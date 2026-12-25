// SPDX-License-Identifier: AGPL-3.0-only
#if canImport(Sampo3DRender)
import Testing
import Sampo3DRender
@testable import ModelViewerWGPU

/// The renderer's memory cap at launch: what iOS lets the process use, handed to Sampo3D once.
@Suite("Renderer memory limit") struct RendererMemoryLimitTests {
    private struct Refused: Error, CustomStringConvertible { let description = "already made" }

    /// Applies `reading`, and returns what came of it and what the renderer was told.
    private func apply(_ reading: ProcessMemory.Reading,
                       refusing: Bool = false) -> (outcome: RendererMemoryLimit.Outcome, limits: [UInt64?]) {
        var limits: [UInt64?] = []
        let outcome = RendererMemoryLimit.apply(reading) { limit in
            limits.append(limit?.bytes)
            if refusing { throw Refused() }
        }
        return (outcome, limits)
    }

    /// What's left plus what's used is where iOS ends the app.
    @Test func theLimitIsWhatIsLeftPlusWhatIsUsed() {
        let result = apply(.measured(available: 3_000_000_000, footprint: 540_000_000))
        #expect(result.outcome == .limited(bytes: 3_540_000_000))
        #expect(result.limits == [3_540_000_000])
    }

    /// 0 means iOS gave no figure: a limit of the footprint alone would refuse everything.
    @Test func noFigureSetsNoLimit() {
        let result = apply(.measured(available: 0, footprint: 540_000_000))
        #expect(result.outcome == .unlimited)
        #expect(result.limits.isEmpty)
    }

    @Test func theSimulatorAndTheMacSetNoLimit() {
        let result = apply(.unavailable)
        #expect(result.outcome == .unlimited)
        #expect(result.limits.isEmpty)
        #if !os(iOS) || targetEnvironment(simulator)
        #expect(ProcessMemory.read() == .unavailable)
        #endif
    }

    /// A footprint that can't be read is a failure to report, not a guess.
    @Test func anUnreadableFootprintIsReported() {
        let result = apply(.failed(status: 5))
        #expect(result.outcome == .failed("task_info returned 5"))
        #expect(result.limits.isEmpty)
    }

    /// The renderer's refusal comes back as an outcome, so launch goes on and 3D still draws.
    @Test func aRefusedLimitIsReportedAndNotThrown() {
        let result = apply(.measured(available: 1, footprint: 1), refusing: true)
        #expect(result.outcome == .failed("already made"))
    }
}
#endif
