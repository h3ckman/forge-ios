// SPDX-License-Identifier: MPL-2.0
#if canImport(Vision)
import CoreVideo
import Foundation
import Vision

extension SubjectMask {
    /// Vision's subject mask (`VNGenerateForegroundInstanceMaskRequest`) over a camera image,
    /// in the image's own orientation, so it lines up with the frame's depth map. `nil` when
    /// Vision finds no prominent object. Tens of milliseconds: call it off the main actor.
    public static func foregroundInstances(in pixelBuffer: CVPixelBuffer) throws -> SubjectMask? {
        let request = VNGenerateForegroundInstanceMaskRequest()
        try VNImageRequestHandler(cvPixelBuffer: pixelBuffer, orientation: .up).perform([request])
        guard let observation = request.results?.first, !observation.allInstances.isEmpty else { return nil }
        let labels = observation.instanceMask
        CVPixelBufferLockBaseAddress(labels, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(labels, .readOnly) }
        guard let base = CVPixelBufferGetBaseAddress(labels) else { return nil }
        let width = CVPixelBufferGetWidth(labels), height = CVPixelBufferGetHeight(labels)
        let stride = CVPixelBufferGetBytesPerRow(labels)
        var values = [UInt8]()
        values.reserveCapacity(width * height)
        for y in 0..<height {
            values.append(contentsOf: UnsafeBufferPointer(start: base.advanced(by: y * stride).assumingMemoryBound(to: UInt8.self), count: width))
        }
        return SubjectMask(width: width, height: height, labels: values)
    }
}
#endif
