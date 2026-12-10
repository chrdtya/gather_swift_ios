import Foundation

struct APIError: LocalizedError {
    let status: Int
    let message: String
    var fields: [String: String] = [:]
    /// Raw JSON body, kept so callers can decode a non-2xx success-like reply (e.g. 409 "already").
    var body: Data? = nil

    var errorDescription: String? { message }
    var result: String? { fields["result"] }
}

/// Small async/await client for the Gather Node.js API.
final class API: @unchecked Sendable {
    var token: String?
    private let session: URLSession = {
        let c = URLSessionConfiguration.default
        c.timeoutIntervalForRequest = 15
        return URLSession(configuration: c)
    }()

    static let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.keyDecodingStrategy = .convertFromSnakeCase
        let withFraction = ISO8601DateFormatter()
        withFraction.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let plain = ISO8601DateFormatter()
        plain.formatOptions = [.withInternetDateTime]
        d.dateDecodingStrategy = .custom { decoder in
            let c = try decoder.singleValueContainer()
            let s = try c.decode(String.self)
            if let date = withFraction.date(from: s) ?? plain.date(from: s) { return date }
            throw DecodingError.dataCorruptedError(in: c, debugDescription: "Unrecognised date: \(s)")
        }
        return d
    }()

    // MARK: core

    func send<T: Decodable>(_ method: String, _ path: String, query: [String: String] = [:], body: [String: Any]? = nil, as type: T.Type = T.self) async throws -> T {
        let data = try await raw(method, path, query: query, body: body)
        do {
            return try API.decoder.decode(T.self, from: data)
        } catch {
            throw APIError(status: 0, message: "Unexpected response from the server.")
        }
    }

    func raw(_ method: String, _ path: String, query: [String: String] = [:], body: [String: Any]? = nil) async throws -> Data {
        var comps = URLComponents(url: Config.baseURL.appendingPathComponent(path), resolvingAgainstBaseURL: false)!
        if !query.isEmpty { comps.queryItems = query.map { URLQueryItem(name: $0.key, value: $0.value) } }
        var req = URLRequest(url: comps.url!)
        req.httpMethod = method
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        if let token { req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization") }
        if let body {
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
            req.httpBody = try JSONSerialization.data(withJSONObject: body)
        }

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: req)
        } catch let e as URLError where e.code == .cancelled {
            throw e
        } catch {
            throw APIError(status: 0, message: "Can't reach the server. Is `npm run dev` running and is Config.baseURL correct?")
        }

        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(status) else {
            var message = "Something went wrong (\(status))."
            var fields: [String: String] = [:]
            if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let err = json["error"] as? [String: Any] {
                message = err["message"] as? String ?? message
                fields = err["fields"] as? [String: String] ?? [:]
            }
            throw APIError(status: status, message: message, fields: fields, body: data)
        }
        return data
    }

    // MARK: endpoints

    func login(email: String, password: String) async throws -> AuthResponse {
        try await send("POST", "auth/login", body: ["email": email, "password": password])
    }

    func register(name: String, email: String, password: String) async throws -> AuthResponse {
        try await send("POST", "auth/register", body: ["name": name, "email": email, "password": password])
    }

    func me() async throws -> MeResponse { try await send("GET", "auth/me") }

    func events(category: String?, query: String?) async throws -> EventList {
        var q: [String: String] = [:]
        if let category, category != "All" { q["category"] = category }
        if let query, !query.isEmpty { q["q"] = query }
        return try await send("GET", "events", query: q)
    }

    func event(_ id: Int) async throws -> Event {
        try await send("GET", "events/\(id)", as: DataEnvelope<Event>.self).data
    }

    func registerFor(_ eventId: Int) async throws -> Ticket {
        try await send("POST", "events/\(eventId)/register", as: DataEnvelope<Ticket>.self).data
    }

    func cancel(_ eventId: Int) async throws {
        _ = try await raw("DELETE", "events/\(eventId)/register")
    }

    func tickets() async throws -> [Ticket] {
        try await send("GET", "tickets", as: DataEnvelope<[Ticket]>.self).data
    }

    func staffEvents() async throws -> [StaffEvent] {
        try await send("GET", "staff/events", as: DataEnvelope<[StaffEvent]>.self).data
    }

    func attendees(_ eventId: Int) async throws -> [Attendee] {
        try await send("GET", "staff/events/\(eventId)/attendees", as: DataEnvelope<[Attendee]>.self).data
    }

    /// Returns the response for both "ok" (200) and "already" (409).
    func checkIn(eventId: Int, qr: String? = nil, code: String? = nil) async throws -> CheckInResponse {
        var body: [String: Any] = ["event_id": eventId]
        if let qr { body["qr"] = qr }
        if let code { body["code"] = code }
        do {
            return try await send("POST", "staff/checkin", body: body)
        } catch let e as APIError where e.status == 409 {
            if let data = e.body, let already = try? API.decoder.decode(CheckInResponse.self, from: data) {
                return already
            }
            throw e
        }
    }
}
