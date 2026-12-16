import Foundation
import LoungeKit

/// Map positions for walking-graph nodes (lounges, checkpoints, gate areas) placed by hand on the
/// real indoor map. Bundled data has no node coordinates yet, so these fill the gap until they are
/// checked and folded back into the shared data (Settings → Map pins → Share).
struct PinStore: Codable, Equatable {
    /// "SFO/sfo_centurion_t2" → coordinate and floor.
    var pins: [String: Pin] = [:]

    struct Pin: Codable, Equatable {
        var lat: Double
        var lon: Double
        var level: Int?
    }

    private static let key = "nodePins.v1"

    static func load() -> PinStore {
        guard let d = UserDefaults.standard.data(forKey: key),
              let s = try? JSONDecoder().decode(PinStore.self, from: d) else { return PinStore() }
        return s
    }

    func save() {
        if let d = try? JSONEncoder().encode(self) { UserDefaults.standard.set(d, forKey: Self.key) }
    }

    mutating func set(_ airport: String, _ node: String, _ c: Coordinate, level: Int?) {
        pins["\(airport)/\(node)"] = Pin(lat: c.lat, lon: c.lon, level: level)
    }

    /// Copies pins onto the airport nodes. Bundled coordinates win only where no pin exists.
    func apply(to data: inout LoungeData) {
        for (code, var airport) in data.airports {
            for i in airport.nodes.indices {
                if let p = pins["\(code)/\(airport.nodes[i].id)"] {
                    airport.nodes[i].coordinate = Coordinate(lat: p.lat, lon: p.lon)
                    airport.nodes[i].level = p.level ?? airport.nodes[i].level
                }
            }
            data.airports[code] = airport
        }
    }

    /// JSON to share back so the pins can be added to the bundled data.
    var exportJSON: String {
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        return (try? enc.encode(pins)).flatMap { String(data: $0, encoding: .utf8) } ?? "{}"
    }
}
