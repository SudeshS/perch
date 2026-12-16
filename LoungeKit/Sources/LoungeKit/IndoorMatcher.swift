import Foundation

/// A labeled point from an indoor map: OpenStreetMap data bundled with the app, or Mapbox's
/// indoor layer read live on the phone (Mapbox's terms don't allow storing that, so it never is).
public struct IndoorFeature: Codable, Hashable, Sendable {
    public enum Kind: String, Codable, Sendable { case gate, lounge, security }
    public var kind: Kind
    public var name: String
    public var coordinate: Coordinate
    /// OSM `level`, when present. Mapbox floor ids are opaque, so they aren't kept here.
    public var level: Int?
    public var source: String

    public init(kind: Kind, name: String, coordinate: Coordinate, level: Int? = nil, source: String) {
        self.kind = kind; self.name = name; self.coordinate = coordinate; self.level = level; self.source = source
    }
}

public struct PlacedNode: Hashable, Sendable {
    public var coordinate: Coordinate
    public var level: Int?
    /// What the position came from, e.g. "gate D4 (OpenStreetMap)".
    public var basis: String
}

/// Gives walking-graph nodes map positions by matching them to indoor-map features:
/// gate-area nodes to the middle of their gates, lounge nodes to a lounge with a matching name,
/// checkpoints to the security area nearest the gates they lead to.
public enum IndoorMatcher {
    /// How far (meters) a matched lounge may be from the gate area it connects to.
    static let maxLoungeDistance = 250.0

    public static func place(airport: Airport, lounges: [Lounge], features: [IndoorFeature]) -> [String: PlacedNode] {
        var out: [String: PlacedNode] = [:]
        let gates: [(ParsedGate, IndoorFeature)] = features.filter { $0.kind == .gate }
            .compactMap { f in ParsedGate(f.name).map { ($0, f) } }

        for node in airport.nodes {
            if let ranges = node.gates, !ranges.isEmpty {
                let inRange = gates.filter { g in ranges.contains { $0.contains(g.0) } }.map(\.1)
                if let c = centroid(inRange.map(\.coordinate)) {
                    out[node.id] = PlacedNode(coordinate: c, level: mode(inRange.compactMap(\.level)),
                                              basis: "\(inRange.count) gates (\(inRange.first!.source))")
                }
            }
        }

        let loungeFeatures = features.filter { $0.kind == .lounge }
        // Only open lounges: a closed one (SFO's Terminal 3 Centurion) would grab the temporary one's spot.
        for lounge in lounges where lounge.airport == airport.code && lounge.status == .open {
            guard out[lounge.node] == nil else { continue }
            let candidates = loungeFeatures.filter { nameScore(lounge.name, $0.name) >= 0.6 }
            guard !candidates.isEmpty else { continue }
            // Brands repeat (several United Clubs) and a name can match a lounge in another
            // terminal, so a match must sit near the lounge's neighbouring gate area.
            let near = neighbours(of: lounge.node, in: airport).compactMap { out[$0]?.coordinate }
            let pick: IndoorFeature?
            if let anchor = centroid(near) {
                pick = candidates.filter { $0.coordinate.distance(to: anchor) <= maxLoungeDistance }
                    .min { $0.coordinate.distance(to: anchor) < $1.coordinate.distance(to: anchor) }
            } else {
                pick = candidates.count == 1 ? candidates[0] : nil
            }
            if let pick {
                out[lounge.node] = PlacedNode(coordinate: pick.coordinate, level: pick.level, basis: "\(pick.name) (\(pick.source))")
            }
        }

        let security = features.filter { $0.kind == .security }
        for node in airport.checkpoints where out[node.id] == nil {
            let near = neighbours(of: node.id, in: airport).compactMap { out[$0]?.coordinate }
            guard let anchor = centroid(near),
                  let s = security.min(by: { $0.coordinate.distance(to: anchor) < $1.coordinate.distance(to: anchor) }),
                  s.coordinate.distance(to: anchor) < 700 else { continue }
            out[node.id] = PlacedNode(coordinate: s.coordinate, level: s.level, basis: "nearest security area (\(s.source))")
        }
        return out
    }

    /// Exact position of one gate, e.g. "D12", when the features list it.
    public static func gate(_ raw: String?, in features: [IndoorFeature]) -> IndoorFeature? {
        guard let raw, let want = ParsedGate(raw) else { return nil }
        return features.first { $0.kind == .gate && ParsedGate($0.name) == want }
    }

    /// Words that don't tell lounges apart. "Club" is here so "Gaslight Club" can't match "United Club".
    static let stop: Set<String> = ["the", "lounge", "lounges", "club", "at", "by", "and", "of", "airport", "international",
                                    "terminal", "temporary", "american", "express", "airlines", "airline", "air", "lines"]

    static func tokens(_ s: String) -> Set<String> {
        // Drop parenthetical notes such as "(temporary)".
        let noParens = s.replacingOccurrences(of: "\\([^)]*\\)", with: " ", options: .regularExpression)
        let cleaned = noParens.lowercased().map { $0.isLetter || $0.isNumber ? $0 : " " }
        return Set(String(cleaned).split(separator: " ").map(String.init)).subtracting(stop)
    }

    /// Overlap of the distinctive words (Jaccard), so "Centurion Lounge" matches
    /// "The Centurion Lounge by American Express" but "United Club" doesn't match "United Polaris Lounge".
    static func nameScore(_ a: String, _ b: String) -> Double {
        let ta = tokens(a), tb = tokens(b)
        guard !ta.isEmpty, !tb.isEmpty else { return 0 }
        return Double(ta.intersection(tb).count) / Double(ta.union(tb).count)
    }

    static func neighbours(of id: String, in airport: Airport) -> [String] {
        airport.edges.compactMap { $0.from == id ? $0.to : ($0.to == id ? $0.from : nil) }
    }

    static func centroid(_ pts: [Coordinate]) -> Coordinate? {
        guard !pts.isEmpty else { return nil }
        return Coordinate(lat: pts.map(\.lat).reduce(0, +) / Double(pts.count),
                          lon: pts.map(\.lon).reduce(0, +) / Double(pts.count))
    }

    static func mode(_ xs: [Int]) -> Int? {
        Dictionary(grouping: xs, by: { $0 }).max { $0.value.count < $1.value.count }?.key
    }
}

extension LoungeData {
    /// Applies positions to nodes that don't have one yet (or all of them, with `overwrite`).
    public mutating func applyPlacements(_ placed: [String: PlacedNode], airport code: String, overwrite: Bool = false) {
        guard var a = airports[code] else { return }
        for i in a.nodes.indices {
            if let p = placed[a.nodes[i].id], overwrite || a.nodes[i].coordinate == nil {
                a.nodes[i].coordinate = p.coordinate
                a.nodes[i].level = p.level ?? a.nodes[i].level
            }
        }
        airports[code] = a
    }
}

extension LoungeData {
    /// Places every airport's nodes from its bundled OpenStreetMap features. Bundled node
    /// coordinates, if any, are kept.
    public mutating func placeFromBundledFeatures() {
        for (code, a) in airports {
            guard let f = a.features, !f.isEmpty else { continue }
            applyPlacements(IndoorMatcher.place(airport: a, lounges: lounges, features: f), airport: code)
        }
    }
}
