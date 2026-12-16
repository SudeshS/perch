import Foundation

/// A range of gates served by one graph node, e.g. prefix "D", 10...20 covers D10–D20.
public struct GateRange: Codable, Hashable, Sendable {
    public var prefix: String
    public var from: Int
    public var to: Int

    public func contains(_ gate: ParsedGate) -> Bool {
        gate.prefix.caseInsensitiveCompare(prefix) == .orderedSame && (from...to).contains(gate.number)
    }
}

public struct ParsedGate: Hashable, Sendable {
    public var prefix: String
    public var number: Int

    /// Parses "D12", "B31", "148", "C-74", "Gate 42A". Trailing letters after the number are ignored.
    public init?(_ raw: String) {
        var s = raw.uppercased().replacingOccurrences(of: "GATE", with: "")
        s = s.filter { !$0.isWhitespace && $0 != "-" }
        let letters = s.prefix { $0.isLetter }
        let rest = s.dropFirst(letters.count)
        let digits = rest.prefix { $0.isNumber }
        guard let n = Int(digits) else { return nil }
        prefix = String(letters)
        number = n
    }
}

public enum NodeKind: String, Codable, Sendable {
    case checkpoint, gates, lounge, hall, train
}

public struct AirportNode: Codable, Identifiable, Hashable, Sendable {
    public var id: String
    public var name: String
    public var kind: NodeKind
    public var terminal: String
    public var gates: [GateRange]?
    /// Where the node is on the map. Optional: only set once checked against a real map.
    public var coordinate: Coordinate?
    /// Floor number as Apple's CLFloor counts it (0 = ground), when known.
    public var level: Int?
}

public enum EdgeKind: String, Codable, Sendable {
    /// Walking airside.
    case walk
    /// Airside train or people mover.
    case train
    /// Leaving the secure area and clearing security again.
    case landside
}

public struct AirportEdge: Codable, Hashable, Sendable {
    public var from: String
    public var to: String
    public var minutes: Double
    public var kind: EdgeKind
    public var note: String?
}

public struct Airport: Codable, Identifiable, Hashable, Sendable {
    public var code: String
    public var name: String
    public var timeZone: String
    public var nodes: [AirportNode]
    public var edges: [AirportEdge]
    public var walkingConfidence: Confidence
    public var notes: String?
    /// Roughly the middle of the terminals, used to point the map before node pins exist.
    public var center: Coordinate?
    /// Gates and lounges from OpenStreetMap (ODbL), used to place nodes on the map.
    public var features: [IndoorFeature]?

    public var id: String { code }

    public var tz: TimeZone { TimeZone(identifier: timeZone) ?? .current }

    public func node(_ id: String) -> AirportNode? { nodes.first { $0.id == id } }

    public var checkpoints: [AirportNode] { nodes.filter { $0.kind == .checkpoint } }

    /// Finds the node serving a gate. Uses the terminal to break ties where gate numbers repeat
    /// across terminals (JFK and LAX use bare numbers in several terminals).
    public func node(forGate gate: String?, terminal: String? = nil) -> AirportNode? {
        guard let gate, let parsed = ParsedGate(gate) else { return nil }
        let matches = nodes.filter { $0.gates?.contains { $0.contains(parsed) } ?? false }
        if matches.count <= 1 { return matches.first }
        if let terminal, let t = matches.first(where: { Self.sameTerminal($0.terminal, terminal) }) { return t }
        return matches.first
    }

    /// A reasonable stand-in when only the terminal is known: the terminal's first checkpoint.
    public func defaultNode(forTerminal terminal: String?) -> AirportNode? {
        if let terminal, let c = checkpoints.first(where: { Self.sameTerminal($0.terminal, terminal) }) { return c }
        return checkpoints.first
    }

    static func sameTerminal(_ a: String, _ b: String) -> Bool {
        func norm(_ s: String) -> String {
            s.uppercased().replacingOccurrences(of: "TERMINAL", with: "").filter { !$0.isWhitespace }
        }
        return norm(a) == norm(b)
    }
}
