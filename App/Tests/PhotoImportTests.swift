// SPDX-License-Identifier: AGPL-3.0-only
import CaptureKit
import CoreGraphics
import Foundation
import ImageIO
import ProjectFormat
import Testing
import UniformTypeIdentifiers
@testable import Forge

/// Photos picked from Photos or Files, and what Make a model says when it can't build
/// (forge-ios#59).
@Suite("Create: importing photos and build failures") @MainActor
struct PhotoImportTests {
    static func jpeg(width: Int = 64, height: Int = 48) -> Data {
        let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                                space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        context.setFillColor(red: 0.2, green: 0.5, blue: 0.7, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        let out = NSMutableData()
        let destination = CGImageDestinationCreateWithData(out, UTType.jpeg.identifier as CFString, 1, nil)!
        CGImageDestinationAddImage(destination, context.makeImage()!, nil)
        CGImageDestinationFinalize(destination)
        return out as Data
    }

    static func staging() -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("import-\(UUID().uuidString)", isDirectory: true)
    }

    /// Lets the test release each photo's load in turn.
    actor Gate {
        private var waiting: [Int: CheckedContinuation<Void, Never>] = [:]
        private var opened: Set<Int> = []
        func wait(_ index: Int) async {
            if opened.contains(index) { return }
            await withCheckedContinuation { waiting[index] = $0 }
        }
        func open(_ index: Int) {
            opened.insert(index)
            waiting.removeValue(forKey: index)?.resume()
        }
        func isWaiting(_ index: Int) -> Bool { waiting[index] != nil }
    }

    @Test("While 29 picked photos arrive, the count says how many are still coming and Make a model waits")
    func countWhileImporting() async throws {
        let staging = Self.staging()
        defer { try? FileManager.default.removeItem(at: staging) }
        let session = CaptureSession(staging: staging)
        let gate = Gate()
        let photo = Self.jpeg()
        let task = Task { await session.importPhotos(count: 29, maxDimension: nil) { index in
            await gate.wait(index)
            return photo
        } }
        for index in 0..<7 { await gate.open(index) }
        while !(await gate.isWaiting(7)) { await Task.yield() }
        #expect(session.record.photos.count == 7)
        #expect(session.photosBeingAdded == 22)
        #expect(session.scanSource == nil)
        for index in 7..<29 { await gate.open(index) }
        let failures = await task.value
        #expect(failures.isEmpty)
        #expect(session.record.photos.count == 29)
        #expect(session.photosBeingAdded == 0)
        #expect(session.importedPhotos == 29)
        #expect(session.scanSource == .photos)
    }

    @Test("Imported photos are stored under the extension their bytes have")
    func storedByContent() async throws {
        let staging = Self.staging()
        defer { try? FileManager.default.removeItem(at: staging) }
        let session = CaptureSession(staging: staging)
        let photo = Self.jpeg()
        await session.importPhotos(count: 1, maxDimension: nil) { _ in photo }
        let file = try #require(session.record.photos.first?.file)
        #expect(file.hasSuffix(".jpg"))
        #expect(try Data(contentsOf: session.stagedCaptureFolder.appendingPathComponent(file)) == photo)
    }

    @Test("Something that isn't an image is reported and left out")
    func notAnImage() async throws {
        let staging = Self.staging()
        defer { try? FileManager.default.removeItem(at: staging) }
        let session = CaptureSession(staging: staging)
        let photo = Self.jpeg()
        let failures = await session.importPhotos(count: 3, maxDimension: nil) { index in
            index == 1 ? Data("not a photo".utf8) : (index == 2 ? nil : photo)
        }
        #expect(failures == [.notAnImage, .notAnImage])
        #expect(session.record.photos.count == 1)
        #expect(session.photosBeingAdded == 0)
    }

    @Test("Error 6 reads as plain words with what to do next, never the framework's domain or code")
    func error6Words() {
        let failure = ReconstructionFailure(NSError(domain: "CoreOC.PhotogrammetrySession.Error", code: 6))
        #expect(failure == .processingFailed)
        let message = ScanModelSession.message(for: failure, source: .photos)
        #expect(message.contains("matched"))
        #expect(message.contains("Walk around"))
        for source in [ScanModelSession.Source.photos, .objectCapture, .mixed] {
            for failure in [ReconstructionFailure.unsupported, .unreadableImages, .processingFailed,
                            .outOfSpace(requiredBytes: nil), .outOfSpace(requiredBytes: 2_000_000_000), .couldNotWrite, .other] {
                let text = ScanModelSession.message(for: failure, source: source)
                #expect(!text.isEmpty)
                #expect(!text.contains("CoreOC") && !text.contains("PhotogrammetrySession") && !text.contains("error 6"))
            }
        }
    }
}
