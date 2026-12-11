// SPDX-License-Identifier: MPL-2.0
import Foundation
import Testing
@testable import CaptureKit

@Suite("Reconstruction failures")
struct ReconstructionFailureTests {
    @Test("CoreOC's error 6 (processError) means the photos couldn't be reconstructed")
    func processError() {
        let error = NSError(domain: "CoreOC.PhotogrammetrySession.Error", code: 6)
        #expect(ReconstructionFailure(error) == .processingFailed)
    }

    @Test("Every internal CoreOC case maps to a plain failure", arguments: [
        (0, ReconstructionFailure.processingFailed), (1, .couldNotWrite), (2, .unreadableImages),
        (3, .other), (4, .other), (5, .unreadableImages), (6, .processingFailed),
        (7, .outOfSpace(requiredBytes: nil)), (8, .other),
    ])
    func internalCases(code: Int, expected: ReconstructionFailure) {
        #expect(ReconstructionFailure.classify(domain: "CoreOC.PhotogrammetrySession.Error", code: code) == expected)
    }

    @Test("The public RealityFoundation cases map too", arguments: [
        (0, ReconstructionFailure.unreadableImages), (1, .couldNotWrite), (2, .outOfSpace(requiredBytes: nil)),
    ])
    func publicCases(code: Int, expected: ReconstructionFailure) {
        #expect(ReconstructionFailure.classify(domain: "RealityFoundation.PhotogrammetrySession.Error", code: code) == expected)
    }

    @Test("A full disk is out of space; unknown errors are other")
    func otherDomains() {
        #expect(ReconstructionFailure(CocoaError(.fileWriteOutOfSpace)) == .outOfSpace(requiredBytes: nil))
        #expect(ReconstructionFailure(POSIXError(.ENOSPC)) == .outOfSpace(requiredBytes: nil))
        #expect(ReconstructionFailure(URLError(.badURL)) == .other)
        #expect(ReconstructionFailure(ReconstructionFailure.unsupported) == .unsupported)
    }
}
