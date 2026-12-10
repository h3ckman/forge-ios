// SPDX-License-Identifier: MPL-2.0
import Foundation
import Testing
@testable import PrinterKit

@Suite("Upload")
struct UploadTests {
    let gcode = Data("G28\nG1 X10 Y10 F3000\nM400\n".utf8)

    /// The multipart parts of a body: name → (filename, content).
    func parts(of request: HTTPRequest) throws -> [String: (filename: String?, content: Data)] {
        let contentType = try #require(request.headers["Content-Type"])
        #expect(contentType.hasPrefix("multipart/form-data; boundary="))
        let boundary = String(contentType.dropFirst("multipart/form-data; boundary=".count))
        let body = String(decoding: request.body, as: UTF8.self)
        #expect(body.hasSuffix("--\(boundary)--\r\n"))

        var result: [String: (String?, Data)] = [:]
        for chunk in body.components(separatedBy: "--\(boundary)") {
            guard let headerEnd = chunk.range(of: "\r\n\r\n") else { continue }
            let header = String(chunk[..<headerEnd.lowerBound])
            var content = String(chunk[headerEnd.upperBound...])
            // "\r\n" is a single Character in Swift, so one removeLast drops it.
            if content.hasSuffix("\r\n") { content.removeLast() }
            guard let name = header.firstMatch(of: /name="([^"]*)"/)?.1 else { continue }
            let filename = header.firstMatch(of: /filename="([^"]*)"/).map { String($0.1) }
            result[String(name)] = (filename, Data(content.utf8))
        }
        return result
    }

    @Test("Upload is a multipart POST with root, path, checksum, and print=true")
    func uploadShape() async throws {
        let server = try MockMoonraker()
        let http = MockHTTPClient(response: HTTPResponse(status: 201, body: try fixture("upload_response").encoded()))
        let host = try makeHost(server: server, http: http)

        let result = try await host.upload(gcode, filename: "cube.gcode", options: UploadOptions(path: "forge", startPrint: true))

        let request = try #require(await http.requests.first)
        #expect(request.method == "POST")
        #expect(request.url.absoluteString == "http://printer.local:7125/server/files/upload")
        #expect(request.headers["X-Api-Key"] == "test-api-key")

        let form = try parts(of: request)
        #expect(form["root"]?.content == Data("gcodes".utf8))
        #expect(form["path"]?.content == Data("forge".utf8))
        #expect(form["print"]?.content == Data("true".utf8))
        #expect(form["file"]?.filename == "cube.gcode")
        #expect(form["file"]?.content == gcode)

        #if canImport(CryptoKit)
        // SHA-256 of the G-code above, lowercase hex (from `shasum -a 256`).
        let expected = "416e98424394c63d6246639c2e81cf18e4a11a24aa974f28d769f771e29c8fec"
        let sent = try #require(form["checksum"]).content
        #expect(String(decoding: sent, as: UTF8.self) == expected)
        #expect(result.checksum == expected)
        #else
        #expect(form["checksum"] == nil)
        #endif

        #expect(result.item.path == "forge/cube.gcode")
        #expect(result.item.root == "gcodes")
        #expect(result.printStarted)
        #expect(!result.printQueued)
        #expect(result.action == "create_file")
        // Uploading needs no socket: nothing went over JSON-RPC.
        #expect(await server.sent.isEmpty)
    }

    @Test("Save-only uploads leave print out")
    func saveOnly() async throws {
        let http = MockHTTPClient(response: HTTPResponse(status: 201, body: try fixture("upload_response").encoded()))
        let host = try makeHost(server: try MockMoonraker(), http: http, apiKey: nil)
        _ = try await host.upload(gcode, filename: "cube.gcode", options: UploadOptions())
        let request = try #require(await http.requests.first)
        let form = try parts(of: request)
        #expect(form["print"] == nil)
        #expect(form["path"] == nil)
        #expect(request.headers["X-Api-Key"] == nil)
    }

    @Test("422 with a checksum maps to checksumMismatch; 401 to unauthorized")
    func uploadErrors() async throws {
        let http = MockHTTPClient(response: HTTPResponse(status: 422, body: try fixture("checksum_error").encoded()))
        let host = try makeHost(server: try MockMoonraker(), http: http)
        #if canImport(CryptoKit)
        await #expect(throws: PrinterError.checksumMismatch("File checksum mismatch")) {
            try await host.upload(gcode, filename: "a.gcode", options: UploadOptions())
        }
        #endif

        let denied = MockHTTPClient(response: HTTPResponse(status: 401, body: Data(#"{"error":{"code":401,"message":"Unauthorized"}}"#.utf8)))
        let host2 = try makeHost(server: try MockMoonraker(), http: denied)
        await #expect(throws: PrinterError.unauthorized("Unauthorized")) {
            try await host2.upload(gcode, filename: "a.gcode", options: UploadOptions())
        }
    }

    @Test("A wrapped {\"result\": …} upload reply decodes too")
    func wrappedReply() async throws {
        let wrapped: JSONValue = ["result": try fixture("upload_response")]
        let http = MockHTTPClient(response: HTTPResponse(status: 201, body: try wrapped.encoded()))
        let host = try makeHost(server: try MockMoonraker(), http: http)
        let result = try await host.upload(gcode, filename: "cube.gcode", options: UploadOptions())
        #expect(result.item.path == "forge/cube.gcode")
    }

    #if canImport(CryptoKit)
    @Test("SHA-256 hex matches a known vector")
    func checksumVector() {
        #expect(Checksum.sha256Hex(Data("abc".utf8)) == "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad")
    }
    #endif
}
