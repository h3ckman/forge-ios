// SPDX-License-Identifier: MPL-2.0
import Foundation
import Testing
import PrinterKit
import PrinterKitConformance

/// The remote-start preflight (forge D-17) on recorded sessions and plain snapshots. No
/// test here talks to a real printer.
@Suite("Preflight and upload and print")
struct PreflightTests {
    private func moonraker(_ session: String) async throws -> (MoonrakerConnection, ReplayServer) {
        let replay = ReplayServer(session: try ConformanceTests.session("moonraker", session))
        let connection = MoonrakerConnection(
            configuration: .init(endpoint: try PrinterEndpoint("http://printer.local:7125"), requestTimeout: .seconds(2)),
            transport: replay, http: replay
        )
        try await connection.connect()
        return (connection, replay)
    }

    private func preflight(_ connection: some PrinterConnection, hardware: HardwareSnapshot? = nil, machine: MachineDefinition? = nil, requirements: PrintRequirements = PrintRequirements()) async -> Preflight {
        Preflight(
            connected: await connection.connectionState == .connected,
            snapshot: await connection.currentSnapshot,
            capabilities: await connection.capabilities,
            machine: machine, hardware: hardware, requirements: requirements
        )
    }

    private func outcome(_ preflight: Preflight, _ id: PreflightCheck.ID) -> PreflightCheck.Outcome? {
        preflight.checks.first { $0.id == id }?.outcome
    }

    @Test("The printer doctor's concerns are a warning the person must tick")
    func healthConcerns() {
        let concerns: [PreflightConcern] = [.lastJobEndedBySensorFault(.nozzle(0)), .sensorGlitching(.nozzle(0), count: 14)]
        let check = Preflight(connected: true, snapshot: PrinterSnapshot(firmware: .ready), capabilities: [.fileUploading, .jobControlling], concerns: concerns)
        #expect(outcome(check, .printerHealth) == .warning(.health(concerns)))
        #expect(check.needsPerson.contains(.printerHealth))
        #expect(!check.isBlocked)
        #expect(check.clearance(confirmed: [.bedClear, .filamentLoaded]) == nil)
        #expect(check.clearance(confirmed: [.bedClear, .filamentLoaded, .printerHealth]) != nil)
        let none = Preflight(connected: true, snapshot: PrinterSnapshot(firmware: .ready), capabilities: [])
        #expect(outcome(none, .printerHealth) == nil)
    }

    @Test("A printing printer blocks the start")
    func busy() async throws {
        let (connection, _) = try await moonraker("printing")
        let check = await preflight(connection)
        #expect(outcome(check, .printerReady) == .failed(.busy(.printing)))
        #expect(check.isBlocked)
        #expect(check.clearance(confirmed: Set(PreflightCheck.ID.allCases)) == nil)
        await connection.disconnect()
    }

    @Test("Klipper starting up blocks the start")
    func starting() async throws {
        let (connection, _) = try await moonraker("klippy-startup")
        let check = await preflight(connection)
        guard case .failed(.firmware(.starting)) = outcome(check, .printerReady) else {
            Issue.record("expected a firmware failure, got \(String(describing: outcome(check, .printerReady)))")
            return
        }
        await connection.disconnect()
    }

    @Test("An idle printer needs only the person's checks; the bed check shows the webcam")
    func idle() async throws {
        let (connection, _) = try await moonraker("idle")
        let check = await preflight(connection)
        #expect(outcome(check, .printerReady) == .passed)
        #expect(outcome(check, .heatersIdle) == .passed)
        #expect(check.needsPerson == [.bedClear, .filamentLoaded])
        let bed = check.checks.first { $0.id == PreflightCheck.ID.bedClear }
        #expect(bed?.showsWebcam == true)
        #expect(check.clearance(confirmed: [.bedClear]) == nil, "every confirmation is needed")
        #expect(check.clearance(confirmed: [.bedClear, .filamentLoaded]) != nil)
        await connection.disconnect()
    }

    @Test("Nozzle, material and bed against the hardware snapshot and machine")
    func hardware() {
        let snapshot = PrinterSnapshot(firmware: .ready, job: PrintJob(state: .idle))
        let needs = PrintRequirements(nozzleDiameter: 0.4, material: "PETG", bedWidth: 300, bedDepth: 300)
        let machine = MachineDefinition(buildVolume: BuildVolume(x: 235, y: 235, z: 250))

        let wrongNozzle = Preflight(connected: true, snapshot: snapshot, capabilities: [], machine: machine, hardware: HardwareSnapshot(nozzleDiameter: 0.6, loadedMaterial: "pla"), requirements: needs)
        #expect(outcome(wrongNozzle, .nozzle) == .failed(.nozzleMismatch(file: 0.4, fitted: 0.6)))
        #expect(outcome(wrongNozzle, .material) == .warning(.materialMismatch(file: "PETG", loaded: "pla")))
        #expect(outcome(wrongNozzle, .bedSize) == .warning(.bedTooSmall(fileWidth: 300, fileDepth: 300, printer: BuildVolume(x: 235, y: 235, z: 250))))
        #expect(wrongNozzle.isBlocked)

        let unrecorded = Preflight(connected: true, snapshot: snapshot, capabilities: [], requirements: needs)
        #expect(outcome(unrecorded, .nozzle) == .warning(.nozzleUnrecorded(file: 0.4)))
        #expect(outcome(unrecorded, .material) == .warning(.materialUnrecorded(file: "PETG")))
        #expect(outcome(unrecorded, .bedSize) == nil, "no machine: no bed check")
        #expect(outcome(unrecorded, .heatersIdle) == nil, "no heaters reported: no heater check")
        #expect(Set(unrecorded.needsPerson) == [.nozzle, .material, .bedClear, .filamentLoaded])

        let matching = Preflight(connected: true, snapshot: snapshot, capabilities: [], hardware: HardwareSnapshot(nozzleDiameter: 0.4, loadedMaterial: " petg "), requirements: PrintRequirements(nozzleDiameter: 0.4, material: "PETG"))
        #expect(outcome(matching, .nozzle) == .passed)
        #expect(outcome(matching, .material) == .passed)
    }

    @Test("Disconnected, unknown firmware and warm heaters")
    func readiness() {
        #expect(Preflight.readiness(connected: false, snapshot: PrinterSnapshot(firmware: .ready)) == .failed(.notConnected))
        #expect(Preflight.readiness(connected: true, snapshot: PrinterSnapshot(firmware: .unknown)) == .warning(.firmwareUnknown))
        #expect(Preflight.readiness(connected: true, snapshot: PrinterSnapshot(firmware: .ready, job: PrintJob(state: .paused))) == .failed(.busy(.paused)))
        #expect(Preflight.readiness(connected: true, snapshot: PrinterSnapshot(firmware: .ready, job: PrintJob(state: .complete))) == .passed)

        let warm = PrinterSnapshot(firmware: .ready, heaters: [Heater(id: "extruder", role: .nozzle(0), name: "extruder", actual: 150, target: 200)])
        let check = Preflight(connected: true, snapshot: warm, capabilities: [])
        #expect(outcome(check, .heatersIdle) == .warning(.heating(["extruder"])))
        let bed = check.checks.first { $0.id == PreflightCheck.ID.bedClear }
        #expect(bed?.showsWebcam == false, "no camera")
    }

    @Test("Upload and print on Moonraker: upload, then start the uploaded file")
    func uploadAndPrint() async throws {
        let (connection, replay) = try await moonraker("idle")
        let clearance = try #require(await preflight(connection).clearance(confirmed: [.bedClear, .filamentLoaded]))
        let result = try await PrintStart.uploadAndPrint(Data("G28\n".utf8), filename: "conformance.gcode", on: connection, clearance: clearance)
        #expect(result.printStarted)
        let traffic = await replay.traffic.map(\.text)
        let upload = try #require(traffic.firstIndex { $0.hasPrefix("POST") && $0.contains("/server/files/upload") })
        let start = try #require(traffic.firstIndex { $0.contains("\"printer.print.start\"") })
        #expect(upload < start)
        #expect(traffic[start].contains("conformance.gcode"))
        #expect(!traffic[upload].contains("name=\"print\"\r\n\r\ntrue"), "the upload itself never starts the print")
        await connection.disconnect()
    }

    @Test("Upload and print re-checks the printer and doesn't start one that got busy")
    func recheck() async throws {
        let printer = ChangingPrinter()
        let clearance = try #require(Preflight(connected: true, snapshot: await printer.currentSnapshot, capabilities: await printer.capabilities).clearance(confirmed: [.bedClear, .filamentLoaded]))
        await printer.startSomethingElse()
        await #expect(throws: PrintStartError.noLongerReady(.busy(.printing), uploadedAs: "a.gcode")) {
            _ = try await PrintStart.uploadAndPrint(Data("G28\n".utf8), filename: "a.gcode", on: printer, clearance: clearance)
        }
        #expect(await printer.uploaded == ["a.gcode"])
        #expect(await printer.started.isEmpty)
    }

    @Test("A failed upload says nothing reached the printer, and nothing starts")
    func uploadFails() async throws {
        let printer = ChangingPrinter()
        let clearance = try #require(Preflight(connected: true, snapshot: await printer.currentSnapshot, capabilities: await printer.capabilities).clearance(confirmed: [.bedClear, .filamentLoaded]))
        await printer.failUploads(with: .http(status: 507, message: "Insufficient Storage"))
        let error = await #expect(throws: PrintStartError.self) {
            _ = try await PrintStart.uploadAndPrint(Data("G28\n".utf8), filename: "a.gcode", on: printer, clearance: clearance)
        }
        #expect(error == .uploadFailed(.http(status: 507, message: "Insufficient Storage")))
        #expect(error?.uploadedFile == nil)
        #expect(await printer.started.isEmpty)
    }

    @Test("A refused start says where the uploaded file is")
    func startRefused() async throws {
        let printer = ChangingPrinter()
        let clearance = try #require(Preflight(connected: true, snapshot: await printer.currentSnapshot, capabilities: await printer.capabilities).clearance(confirmed: [.bedClear, .filamentLoaded]))
        await printer.refuseStarts(with: .notAllowed("Printer is not ready"))
        let error = await #expect(throws: PrintStartError.self) {
            _ = try await PrintStart.uploadAndPrint(Data("G28\n".utf8), filename: "a.gcode", on: printer, clearance: clearance)
        }
        #expect(error == .startFailed(.notAllowed("Printer is not ready"), uploadedAs: "a.gcode"))
        #expect(error?.uploadedFile == "a.gcode")
        #expect(await printer.uploaded == ["a.gcode"])
    }

    /// The Moonraker mock with a ready, idle printer and cold heaters.
    private func idleMoonraker() async throws -> MockMoonraker {
        let server = try MockMoonraker()
        let idle = try JSONValue(parsing: Data(#"""
            {"eventtime": 1, "status": {
              "webhooks": {"state": "ready", "state_message": "Printer is ready"},
              "print_stats": {"filename": "", "state": "standby"},
              "extruder": {"temperature": 22.0, "target": 0.0},
              "heater_bed": {"temperature": 21.5, "target": 0.0}}}
            """#.utf8))
        await server.setReply("printer.objects.subscribe", .result(idle))
        return server
    }

    @Test("Upload and print on the Moonraker mock when the host refuses the start: the file stays, the error says where")
    func moonrakerRefusesStart() async throws {
        let server = try await idleMoonraker()
        await server.setReply("printer.print.start", .error(code: 400, message: "Printer not ready"))
        let http = MockHTTPClient(response: HTTPResponse(status: 201, body: try fixture("upload_response").encoded()))
        let host = try makeHost(server: server, http: http)
        try await host.connect()
        let clearance = try #require(await preflight(host).clearance(confirmed: [.bedClear, .filamentLoaded]))
        let error = await #expect(throws: PrintStartError.self) {
            _ = try await PrintStart.uploadAndPrint(Data("G28\n".utf8), filename: "cube.gcode", on: host, clearance: clearance)
        }
        guard case .startFailed(.rpc(400, "Printer not ready"), let path)? = error else {
            Issue.record("expected startFailed, got \(String(describing: error))")
            return
        }
        #expect(!path.isEmpty)
        #expect(await http.requests.count == 1, "uploaded once")
        #expect(await server.sent("printer.print.start").count == 1)
        await host.disconnect()
    }

    @Test("Upload and print on the Moonraker mock with a refused key: nothing uploaded, nothing started")
    func moonrakerRefusesKey() async throws {
        let server = try await idleMoonraker()
        let http = MockHTTPClient(response: HTTPResponse(status: 401, body: Data(#"{"error":{"code":401,"message":"Unauthorized"}}"#.utf8)))
        let host = try makeHost(server: server, http: http)
        try await host.connect()
        let clearance = try #require(await preflight(host).clearance(confirmed: [.bedClear, .filamentLoaded]))
        let error = await #expect(throws: PrintStartError.self) {
            _ = try await PrintStart.uploadAndPrint(Data("G28\n".utf8), filename: "cube.gcode", on: host, clearance: clearance)
        }
        if case .uploadFailed(.unauthorized)? = error {} else { Issue.record("expected uploadFailed(.unauthorized), got \(String(describing: error))") }
        #expect(await server.sent("printer.print.start").isEmpty)
        await host.disconnect()
    }
}

/// A printer whose state changes after the preflight.
private actor ChangingPrinter: PrinterConnection, FileUploading, JobControlling {
    let identity = PrinterIdentity(connector: ConnectorID("test"))
    let capabilities: Set<PrinterCapability> = [.fileUploading, .jobControlling]
    let connectionState: ConnectionState = .connected
    private(set) var currentSnapshot = PrinterSnapshot(firmware: .ready, job: PrintJob(state: .idle))
    private(set) var uploaded: [String] = []
    private(set) var started: [String] = []
    private var uploadError: PrinterError?
    private var startError: PrinterError?

    func startSomethingElse() { currentSnapshot.job = PrintJob(state: .printing, file: "other.gcode") }
    func failUploads(with error: PrinterError) { uploadError = error }
    func refuseStarts(with error: PrinterError) { startError = error }

    func connect() async throws {}
    func disconnect() async {}
    func snapshots() async -> AsyncStream<PrinterSnapshot> { AsyncStream { $0.finish() } }
    func events() async -> AsyncStream<PrinterEvent> { AsyncStream { $0.finish() } }
    func files() async throws -> [RemoteFile] { [] }
    func upload(_ data: Data, filename: String, options: UploadOptions) async throws -> UploadResult {
        if let uploadError { throw uploadError }
        uploaded.append(filename)
        return UploadResult(file: RemoteFile(path: filename))
    }
    func deleteFile(_ path: String) async throws {}
    func startPrint(_ path: String) async throws {
        if let startError { throw startError }
        started.append(path)
    }
    func pausePrint() async throws {}
    func resumePrint() async throws {}
    func cancelPrint() async throws {}
}
