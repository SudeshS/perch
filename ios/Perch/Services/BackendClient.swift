import Foundation
import SwiftData
import LoungeKit

/// Talks to the email-import backend (see /backend). All calls need the user's import token.
struct BackendClient {
    let base: URL
    let token: String

    init?(profile: UserProfile) {
        guard let url = URL(string: profile.backendURL), !profile.backendURL.isEmpty else { return nil }
        base = url
        token = profile.importToken
    }

    init(base: URL, token: String) {
        self.base = base
        self.token = token
    }

    struct Registration: Decodable {
        var token: String
        var importAddress: String
    }

    /// Creates a user on the backend and returns their forwarding address and token.
    static func register(base: URL, legalName: String) async throws -> Registration {
        var req = URLRequest(url: base.appendingPathComponent("v1/register"))
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = try JSONEncoder().encode(["legalName": legalName])
        let (data, resp) = try await URLSession.shared.data(for: req)
        try check(resp, data)
        return try JSONDecoder().decode(Registration.self, from: data)
    }

    /// A flight the backend parsed from a forwarded email.
    struct ImportedFlight: Decodable {
        var id: String
        var confirmationCode: String?
        var marketingCarrier: String
        var operatingCarrier: String?
        var flightNumber: String
        var origin: String
        var destination: String
        var departure: Date
        var arrival: Date?
        var departureTerminal: String?
        var departureGate: String?
        var arrivalTerminal: String?
        var arrivalGate: String?
        var cabin: String?
    }

    struct Status: Decodable {
        /// Gmail's forwarding confirmation link, shown once so the user can approve forwarding.
        var forwardingConfirmationURL: String?
        var forwardingConfirmationCode: String?
        var lastEmailAt: Date?
        var skippedNotPassenger: Int?
    }

    func request(_ path: String, query: [URLQueryItem] = []) -> URLRequest {
        var comps = URLComponents(url: base.appendingPathComponent(path), resolvingAgainstBaseURL: false)!
        if !query.isEmpty { comps.queryItems = query }
        var req = URLRequest(url: comps.url!)
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        return req
    }

    static let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .iso8601
        return d
    }()

    func fetchFlights() async throws -> [ImportedFlight] {
        let (data, resp) = try await URLSession.shared.data(for: request("v1/flights"))
        try Self.check(resp, data)
        return try Self.decoder.decode([ImportedFlight].self, from: data)
    }

    func fetchStatus() async throws -> Status {
        let (data, resp) = try await URLSession.shared.data(for: request("v1/status"))
        try Self.check(resp, data)
        return try Self.decoder.decode(Status.self, from: data)
    }

    /// Returns a data pack only when the server has a newer version.
    func fetchDataPack(currentVersion: String) async throws -> Data? {
        let (data, resp) = try await URLSession.shared.data(for: request("v1/data", query: [.init(name: "since", value: currentVersion)]))
        if (resp as? HTTPURLResponse)?.statusCode == 304 { return nil }
        try Self.check(resp, data)
        return data
    }

    struct ServerError: LocalizedError {
        var message: String
        var errorDescription: String? { message }
    }

    static func check(_ resp: URLResponse, _ data: Data) throws {
        guard let http = resp as? HTTPURLResponse else { return }
        guard (200..<300).contains(http.statusCode) else {
            throw ServerError(message: "Server returned \(http.statusCode): \(String(data: data, encoding: .utf8) ?? "")")
        }
    }
}

@MainActor
enum FlightImporter {
    /// Pulls newly parsed flights from the backend and saves any the phone doesn't have yet.
    @discardableResult
    static func sync(state: AppState, context: ModelContext) async -> Int {
        guard let client = BackendClient(profile: state.profile), !state.profile.importToken.isEmpty else { return 0 }
        do {
            let remote = try await client.fetchFlights()
            let existing = try context.fetch(FetchDescriptor<FlightRecord>())
            let known = Set(existing.compactMap(\.remoteId))
            var added = 0
            for f in remote where !known.contains(f.id) {
                // Skip a flight the user already typed in by hand.
                if existing.contains(where: { $0.ident == "\(f.marketingCarrier) \(f.flightNumber)" &&
                    abs($0.scheduledDeparture.timeIntervalSince(f.departure)) < 6 * 3600 }) { continue }
                let r = FlightRecord(marketingCarrier: f.marketingCarrier, flightNumber: f.flightNumber,
                                     origin: f.origin, destination: f.destination, scheduledDeparture: f.departure,
                                     cabin: f.cabin.flatMap(Cabin.init(rawValue:)) ?? .economy, source: .email)
                r.operatingCarrier = f.operatingCarrier
                r.scheduledArrival = f.arrival
                r.departureTerminal = f.departureTerminal
                r.departureGate = f.departureGate
                r.arrivalTerminal = f.arrivalTerminal
                r.arrivalGate = f.arrivalGate
                r.confirmationCode = f.confirmationCode
                r.remoteId = f.id
                context.insert(r)
                added += 1
            }
            try context.save()
            state.lastImportError = nil
            return added
        } catch {
            state.lastImportError = error.localizedDescription
            return 0
        }
    }
}
