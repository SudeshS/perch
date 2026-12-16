import Foundation

/// All reference data the planner needs. Loaded from the bundled JSON, and replaceable at runtime
/// by a newer data pack downloaded from the backend, so rule changes don't need an App Store release.
public struct LoungeData: Sendable {
    public var dataVersion: String
    public var airports: [String: Airport]
    public var lounges: [Lounge]
    public var rules: [AccessRule]
    public var programs: [String: Program]
    public var carriers: [String: Carrier]

    public init(dataVersion: String, airports: [Airport], lounges: [Lounge], rules: [AccessRule],
                programs: [Program], carriers: [Carrier]) {
        self.dataVersion = dataVersion
        self.airports = Dictionary(uniqueKeysWithValues: airports.map { ($0.code, $0) })
        self.lounges = lounges
        self.rules = rules
        self.programs = Dictionary(uniqueKeysWithValues: programs.map { ($0.id, $0) })
        self.carriers = Dictionary(uniqueKeysWithValues: carriers.map { ($0.code, $0) })
    }

    public func lounges(at airport: String) -> [Lounge] {
        lounges.filter { $0.airport == airport.uppercased() }
    }

    public var programList: [Program] {
        programs.values.sorted { ($0.category.rawValue, $0.name) < ($1.category.rawValue, $1.name) }
    }

    /// Expands a user's chosen programs with everything they include, transitively.
    /// Amex Platinum -> Priority Pass Select (Amex); Delta Gold -> SkyTeam Elite Plus.
    public func expand(_ held: Set<String>) -> Set<String> {
        var result = held
        var queue = Array(held)
        while let next = queue.popLast() {
            for inc in programs[next]?.includes ?? [] where !result.contains(inc) {
                result.insert(inc)
                queue.append(inc)
            }
        }
        return result
    }

    public func alliance(of carrier: String) -> String? { carriers[carrier.uppercased()]?.alliance }
}

public enum LoungeDataError: Error {
    case missingResource(String)
}

extension LoungeData {
    struct Manifest: Codable { var dataVersion: String }

    /// The data shipped inside the app.
    public static func bundled() throws -> LoungeData {
        func load<T: Decodable>(_ name: String, as: T.Type) throws -> T {
            guard let url = Bundle.module.url(forResource: name, withExtension: "json") else {
                throw LoungeDataError.missingResource(name)
            }
            return try JSONDecoder().decode(T.self, from: Data(contentsOf: url))
        }
        var d = LoungeData(
            dataVersion: try load("manifest", as: Manifest.self).dataVersion,
            airports: try load("airports", as: [Airport].self),
            lounges: try load("lounges", as: [Lounge].self),
            rules: try load("rules", as: [AccessRule].self),
            programs: try load("programs", as: [Program].self),
            carriers: try load("carriers", as: [Carrier].self)
        )
        d.placeFromBundledFeatures()
        return d
    }

    /// A downloaded data pack: one JSON object holding every file's contents.
    public struct Pack: Codable, Sendable {
        public var dataVersion: String
        public var airports: [Airport]
        public var lounges: [Lounge]
        public var rules: [AccessRule]
        public var programs: [Program]
        public var carriers: [Carrier]
    }

    public static func from(pack data: Data) throws -> LoungeData {
        let p = try JSONDecoder().decode(Pack.self, from: data)
        var d = LoungeData(dataVersion: p.dataVersion, airports: p.airports, lounges: p.lounges,
                           rules: p.rules, programs: p.programs, carriers: p.carriers)
        d.placeFromBundledFeatures()
        return d
    }
}
