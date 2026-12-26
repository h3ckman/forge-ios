// SPDX-License-Identifier: MPL-2.0
import Foundation

/// OctoPrint's AppKeys flow (bundled plugin, OctoPrint 1.3.10 and later): the app
/// asks for a key, the person approves it in OctoPrint's web interface, and the app
/// gets an API key without anyone copying it by hand. Store the key in the Keychain.
///
/// ```swift
/// let appKeys = OctoPrintAppKeys(endpoint: endpoint)
/// guard try await appKeys.isAvailable() else { /* ask for a key by hand */ }
/// let key = try await appKeys.authorize(app: "Forge")   // waits for the person
/// ```
public struct OctoPrintAppKeys: Sendable {
    public enum Decision: Sendable, Equatable {
        /// Still waiting for the person.
        case pending
        case granted(apiKey: String)
        /// Turned down, or it timed out.
        case denied
    }

    public var endpoint: PrinterEndpoint
    private let http: any HTTPClient
    private let requestTimeout: Duration

    public init(endpoint: PrinterEndpoint, http: any HTTPClient = URLSessionHTTPClient(), requestTimeout: Duration = .seconds(10)) {
        self.endpoint = endpoint
        self.http = http
        self.requestTimeout = requestTimeout
    }

    /// `GET /plugin/appkeys/probe`: 204 when the plugin is there. False when it
    /// isn't (ask for a key by hand) or the host isn't OctoPrint.
    public func isAvailable() async throws -> Bool {
        let response = try await send("GET", "/plugin/appkeys/probe")
        switch response.status {
        case 200..<300: return true
        // 404 is OctoPrint without the plugin; other 4xx (an nginx 405 page) is
        // something that isn't OctoPrint at all.
        case 400..<500 where response.status != 401 && response.status != 403: return false
        default: throw PrinterError.fromHTTP(status: response.status, message: OctoPrintConnection.errorMessage(from: response.body))
        }
    }

    /// `POST /plugin/appkeys/request`: starts a request and returns its app token.
    /// `user` limits the approval to that OctoPrint user. The host takes only a few
    /// requests in a short time, then answers 429: `.notAllowed`, with its own words.
    public func request(app: String, user: String? = nil) async throws -> String {
        var body: [String: JSONValue] = ["app": .string(app)]
        if let user { body["user"] = .string(user) }
        let response = try await send("POST", "/plugin/appkeys/request", json: .object(body))
        if response.status == 429 {
            let message = OctoPrintConnection.errorMessage(from: response.body)
            throw PrinterError.notAllowed(message.isEmpty ? "OctoPrint got too many key requests. Try again in a few minutes." : message)
        }
        guard let json = try OctoPrintConnection.decode(response), let token = json["app_token"]?.stringValue else {
            throw PrinterError.decoding("AppKeys reply has no app_token")
        }
        return token
    }

    /// `GET /plugin/appkeys/request/<token>`: 202 pending, 200 granted, 404 denied
    /// or timed out. Poll about once a second: OctoPrint drops a request that isn't
    /// polled for more than 5 seconds.
    public func decision(for token: String) async throws -> Decision {
        let response = try await send("GET", "/plugin/appkeys/request/" + encodePathSegments(token))
        switch response.status {
        case 202: return .pending
        case 404: return .denied
        case 200..<300:
            guard let key = (try? JSONValue(parsing: response.body))?["api_key"]?.stringValue else {
                throw PrinterError.decoding("AppKeys reply has no api_key")
            }
            return .granted(apiKey: key)
        default:
            throw PrinterError.fromHTTP(status: response.status, message: OctoPrintConnection.errorMessage(from: response.body))
        }
    }

    /// Requests a key and waits for the person's decision. Throws `.denied` when
    /// they turn it down, `.timeout` after `timeout`, `.cancelled` if the task is.
    public func authorize(
        app: String, user: String? = nil, pollInterval: Duration = .seconds(1), timeout: Duration = .seconds(300)
    ) async throws -> String {
        let token = try await request(app: app, user: user)
        let clock = ContinuousClock()
        let deadline = clock.now + timeout
        while clock.now < deadline {
            switch try await decision(for: token) {
            case .granted(let key): return key
            case .denied: throw PrinterError.denied("The request was turned down in OctoPrint, or it expired.")
            case .pending:
                do { try await Task.sleep(for: pollInterval) } catch { throw PrinterError.cancelled }
            }
        }
        throw PrinterError.timeout(method: "AppKeys")
    }

    private func send(_ method: String, _ path: String, json: JSONValue? = nil) async throws -> HTTPResponse {
        var headers: [String: String] = [:]
        var body = Data()
        if let json {
            headers["Content-Type"] = "application/json"
            body = try json.encoded()
        }
        let request = HTTPRequest(method: method, url: endpoint.httpURL(path: path), headers: headers, body: body)
        return try await withTimeout(requestTimeout, method: "\(method) \(path)") { [http] in
            try await http.send(request)
        }
    }
}
