// SPDX-License-Identifier: MPL-2.0
import Foundation
import Testing
@testable import PrinterKit
import PrinterKitConformance

/// How a print ends, from what OctoPrint 2.0.3 and 1.11.8 pushed with the virtual printer
/// on 2026-12-26 (h3ckman/forge-ios#22), cut down to the fields that matter. Both sent the
/// same, in the same order.
@Suite("OctoPrint: how a print ends")
struct OctoPrintPrintEndTests {
    static let cube = "parts/cube.gcode"

    /// A push of the state, twice a second.
    static func current(
        _ text: String, _ flags: [String], error: String = "", file: String? = cube, completion: Double? = nil
    ) -> JSONValue {
        ["current": [
            "state": ["text": .string(text), "error": .string(error), "flags": .object(Dictionary(uniqueKeysWithValues: flags.map { ($0, true) }))],
            "job": ["file": ["path": file.map(JSONValue.string) ?? .null]],
            "progress": ["completion": completion.map(JSONValue.number) ?? .null],
        ]]
    }

    static func event(_ type: String, _ payload: JSONValue = ["path": .string(cube)]) -> JSONValue {
        ["event": ["type": .string(type), "payload": payload]]
    }

    static let ready = current("Operational", ["operational", "ready"])
    static let printing = current("Printing", ["operational", "printing"], completion: 1.4)
    static let paused = current("Paused", ["operational", "paused"], completion: 1.4)
    static let cancelling = current("Cancelling", ["operational", "cancelling"], completion: 1.4)
    static let cancelled = [event("PrintCancelling"), event("PrintCancelled"), event("PrintFailed", ["path": .string(cube), "reason": "cancelled"])]
    static let heating = "Heating failed, system stopped! Heater_ID: 0"
    static let offline = current("Offline after error", ["closedOrError"], error: heating, file: nil)

    /// The print events of a printer that pushes `frames` after the socket opened with
    /// `history`, and the last snapshot. The first snapshot is only the baseline.
    func events(_ frames: [JSONValue], history: JSONValue = Self.ready) async throws -> (events: [PrintEvent], last: PrinterSnapshot) {
        let connection = OctoPrintConnection(configuration: .init(endpoint: try PrinterEndpoint("http://octopi.local"), apiKey: "test-key"))
        var detector = PrintEventDetector()
        var events: [PrintEvent] = []
        for frame in [["history": try #require(history["current"])]] + frames {
            await connection.handle(frame: try OctoPrintConnection.encode(frame))
            events += detector.receive(await connection.currentSnapshot)
        }
        return (events, await connection.currentSnapshot)
    }

    @Test("A cancel is reported once")
    func cancel() async throws {
        let (events, last) = try await events([Self.printing] + Self.cancelled + [Self.ready, Self.ready])
        #expect(events == [.started(file: Self.cube), .cancelled(file: Self.cube, message: nil)])
        #expect(last.job?.state == .cancelled)
    }

    @Test("A cancel is reported once when a push shows it on its way", arguments: [printing, paused])
    func slowCancel(_ before: JSONValue) async throws {
        let frames = [Self.event("PrintCancelling"), Self.cancelling, Self.cancelling, Self.event("PrintCancelled"), Self.ready]
        let (events, _) = try await events([before] + frames, history: before)
        #expect(events == [.cancelled(file: Self.cube, message: nil)])
    }

    @Test("A print isn't over while it's being cancelled")
    func cancellingIsBusy() async throws {
        let last = try await events([Self.printing, Self.event("PrintCancelling"), Self.cancelling]).last
        #expect(last.hasActiveJob)
    }

    /// OctoPrint sends no print event at all when the print was paused.
    @Test("A firmware error is reported once, in the printer's words", arguments: [printing, paused])
    func firmwareError(_ before: JSONValue) async throws {
        let frames = [
            Self.event("Error", ["error": .string(Self.heating), "reason": "firmware", "consequence": "emergency"]),
            Self.event("Disconnected", [:]), Self.offline, Self.offline,
        ]
        let (events, last) = try await events([before] + frames, history: before)
        #expect(events == [.failed(file: Self.cube, message: Self.heating)])
        #expect(last.job?.state == .error)
        #expect(last.job?.file == Self.cube)
    }

    /// "Error" lasts a few milliseconds before "Offline after error", so a push rarely has it.
    @Test("A push between the error and the closed port changes nothing")
    func firmwareErrorSeenEarly() async throws {
        let failing = Self.current("Error", ["error", "closedOrError"], error: Self.heating)
        let (events, last) = try await events([Self.printing, failing, Self.offline, Self.offline])
        #expect(events == [.started(file: Self.cube), .failed(file: Self.cube, message: Self.heating)])
        #expect(last.job?.state == .error)
    }

    /// With OctoPrint set to cancel the print, not disconnect, when the firmware reports an
    /// error; its `PrintFailed` then says "cancelled" too.
    @Test("A firmware error that makes OctoPrint cancel is a failure, not a cancel")
    func firmwareErrorCancels() async throws {
        let words = "Filament sensor broken"
        let cancelling = Self.event("PrintCancelling", ["path": .string(Self.cube), "firmwareError": .string(words)])
        let (events, _) = try await events([Self.printing, cancelling] + Self.cancelled.dropFirst() + [Self.ready, Self.ready])
        #expect(events == [.started(file: Self.cube), .failed(file: Self.cube, message: words)])
    }

    @Test("Closing the port ends the print as failed")
    func portClosed() async throws {
        let closed = Self.current("Offline", ["closedOrError"], file: nil)
        let (events, _) = try await events([Self.printing, Self.event("Disconnected", [:]), closed, closed])
        #expect(events == [.started(file: Self.cube), .failed(file: Self.cube, message: "Offline")])
    }

    @Test("A print that ends well is reported once as finished")
    func finished() async throws {
        let frames = [
            Self.printing, Self.current("Finishing", ["operational", "printing", "finishing"], completion: 100), Self.event("PrintDone"),
            Self.current("Operational", ["operational", "ready"], completion: 100), Self.current("Operational", ["operational", "ready"], completion: 100),
        ]
        #expect(try await events(frames).events == [.started(file: Self.cube), .finished(file: Self.cube, printingTime: nil)])
    }

    @Test("The next print of the same file starts fresh, and its end is its own")
    func nextPrint() async throws {
        let again = [Self.event("PrintStarted"), Self.printing, Self.event("PrintDone"), Self.current("Operational", ["operational", "ready"], completion: 100)]
        let (events, _) = try await events([Self.printing] + Self.cancelled + [Self.ready] + again)
        #expect(events == [
            .started(file: Self.cube), .cancelled(file: Self.cube, message: nil),
            .started(file: Self.cube), .finished(file: Self.cube, printingTime: nil),
        ])
    }

    @Test("Choosing another file after a cancel shows that file, not cancelled")
    func otherFile() async throws {
        let other = Self.current("Operational", ["operational", "ready"], file: "other.gcode")
        let last = try await events([Self.printing] + Self.cancelled + [Self.ready, other]).last
        #expect(last.job?.state == .idle)
        #expect(last.job?.file == "other.gcode")
    }

    /// A new socket brings no events from before, so what an earlier one said doesn't count.
    @Test("After a reconnect, an old cancel doesn't end a new print")
    func reconnect() async throws {
        let (events, _) = try await events([Self.printing] + Self.cancelled + [
            Self.ready, ["history": try #require(Self.printing["current"])], Self.current("Operational", ["operational", "ready"], completion: 100),
        ])
        #expect(events.last == .finished(file: Self.cube, printingTime: nil))
    }

    @Test("Once the port is open again, the failed print is gone")
    func reopened() async throws {
        let last = try await events([Self.printing, Self.offline, Self.current("Operational", ["operational", "ready"], file: nil)]).last
        #expect(last.job?.state == .idle)
        #expect(last.firmware == .ready)
    }

    @Test("With nothing printing, an error or a closed port isn't a failed print")
    func nothingPrinting() async throws {
        let failing = Self.current("Error", ["error", "closedOrError"], error: Self.heating)
        for frames in [[Self.offline], [failing, Self.offline]] {
            let (events, last) = try await events(frames)
            #expect(events.isEmpty)
            #expect(last.job?.state == .idle)
        }
    }

    @Test("A cancelled print is forgotten once the port closes")
    func cancelledThenClosed() async throws {
        let closed = Self.current("Offline", ["closedOrError"], file: nil)
        let (events, last) = try await events([Self.printing] + Self.cancelled + [Self.ready, closed, Self.current("Operational", ["operational", "ready"], file: nil)])
        #expect(events == [.started(file: Self.cube), .cancelled(file: Self.cube, message: nil)])
        #expect(last.job?.state == .idle)
    }
}
