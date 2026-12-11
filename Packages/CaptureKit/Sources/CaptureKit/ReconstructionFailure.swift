// SPDX-License-Identifier: MPL-2.0
import Foundation

/// Why building a model from photos stopped, in terms the app can put into plain words.
///
/// `PhotogrammetrySession` reports two kinds of error. Its public
/// `RealityFoundation.PhotogrammetrySession.Error` (invalid images, invalid output, too little
/// storage) and, during processing, the framework's internal `CoreOC.PhotogrammetrySession.Error`,
/// which reaches the app only as a bridged `NSError` with a domain and a case index. Read from
/// the iOS 27 CoreOC binary, the internal cases are, in order: `reconstructionError`,
/// `snapshotURLError`, `imageURLError`, `initError`, `requestError`, `sampleError`,
/// `processError` and `storageFull`. "error 6" is `processError`: the reconstruction itself
/// failed, most often because the photos couldn't be matched to each other.
public enum ReconstructionFailure: Error, Equatable, Sendable {
    /// This device can't reconstruct at all (no Object Capture support, or the Simulator).
    case unsupported
    /// The images couldn't be read, or none of them could be used.
    case unreadableImages
    /// The session read the images but couldn't place them or build a surface: too little
    /// overlap, a plain or shiny object, a moving background, or photos of different things.
    case processingFailed
    /// Not enough free storage to build the model.
    case outOfSpace(requiredBytes: Int64?)
    /// The model or the session's working files couldn't be written.
    case couldNotWrite
    /// Anything else the session reported; the app shows a general message.
    case other

    static let publicDomain = "RealityFoundation.PhotogrammetrySession.Error"
    static let internalDomain = "CoreOC.PhotogrammetrySession.Error"

    /// Classifies any error a `PhotogrammetrySession` reports.
    public init(_ error: any Error) {
        if let failure = error as? ReconstructionFailure {
            self = failure
            return
        }
        let ns = error as NSError
        self = Self.classify(domain: ns.domain, code: ns.code)
    }

    /// Classifies a bridged error by its domain and code (the case index of the Swift enum).
    public static func classify(domain: String, code: Int) -> ReconstructionFailure {
        switch domain {
        case publicDomain:
            switch code {
            case 0: return .unreadableImages      // invalidImages
            case 1: return .couldNotWrite         // invalidOutput
            case 2: return .outOfSpace(requiredBytes: nil)  // insufficientStorage
            default: return .other
            }
        case internalDomain:
            switch code {
            case 0, 6: return .processingFailed   // reconstructionError, processError
            case 1: return .couldNotWrite         // snapshotURLError
            case 2, 5: return .unreadableImages   // imageURLError, sampleError
            case 7: return .outOfSpace(requiredBytes: nil)  // storageFull
            default: return .other                // initError, requestError
            }
        case NSCocoaErrorDomain where code == NSFileWriteOutOfSpaceError:
            return .outOfSpace(requiredBytes: nil)
        case NSPOSIXErrorDomain where code == Int(ENOSPC):
            return .outOfSpace(requiredBytes: nil)
        default:
            return .other
        }
    }
}
