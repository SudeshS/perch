import Foundation

public struct RouteStep: Hashable, Sendable {
    public var from: AirportNode
    public var to: AirportNode
    public var minutes: Double
    public var kind: EdgeKind
    public var note: String?

    public var text: String {
        let mins = Int(minutes.rounded())
        let base: String
        switch kind {
        case .walk: base = "Walk to \(to.name)"
        case .train: base = "Train to \(to.name)"
        case .landside: base = "Leave security and go to \(to.name)"
        }
        if let note { return "\(base). \(note). About \(mins) min." }
        return "\(base). About \(mins) min."
    }
}

public struct Route: Hashable, Sendable {
    public var steps: [RouteStep]
    public var minutes: Double { steps.reduce(0) { $0 + $1.minutes } }
    public var needsRescreening: Bool { steps.contains { $0.kind == .landside } }
    public var usesTrain: Bool { steps.contains { $0.kind == .train } }
    public var changesTerminal: Bool {
        guard let first = steps.first?.from, let last = steps.last?.to else { return false }
        return !Airport.sameTerminal(first.terminal, last.terminal)
    }

    public static let empty = Route(steps: [])
}

/// Shortest-path walking times over an airport's hand-built graph.
public struct WalkGraph: Sendable {
    public let airport: Airport
    private let adjacency: [String: [AirportEdge]]

    public init(airport: Airport) {
        self.airport = airport
        var adj: [String: [AirportEdge]] = [:]
        for e in airport.edges {
            adj[e.from, default: []].append(e)
            // Edges are walkable in both directions.
            adj[e.to, default: []].append(AirportEdge(from: e.to, to: e.from, minutes: e.minutes, kind: e.kind, note: e.note))
        }
        adjacency = adj
    }

    /// Dijkstra. Graphs are tiny (tens of nodes), so a linear scan for the minimum is fine.
    public func route(from start: String, to goal: String) -> Route? {
        if start == goal { return .empty }
        guard airport.node(start) != nil, airport.node(goal) != nil else { return nil }
        var dist: [String: Double] = [start: 0]
        var prev: [String: AirportEdge] = [:]
        var open: Set<String> = [start]
        var done: Set<String> = []
        while let current = open.min(by: { dist[$0, default: .infinity] < dist[$1, default: .infinity] }) {
            open.remove(current)
            if current == goal { break }
            done.insert(current)
            for e in adjacency[current] ?? [] where !done.contains(e.to) {
                let d = dist[current, default: .infinity] + e.minutes
                if d < dist[e.to, default: .infinity] {
                    dist[e.to] = d
                    prev[e.to] = e
                    open.insert(e.to)
                }
            }
        }
        guard dist[goal] != nil else { return nil }
        var steps: [RouteStep] = []
        var cursor = goal
        while let e = prev[cursor] {
            guard let a = airport.node(e.from), let b = airport.node(e.to) else { return nil }
            steps.append(RouteStep(from: a, to: b, minutes: e.minutes, kind: e.kind, note: e.note))
            cursor = e.from
        }
        return Route(steps: steps.reversed())
    }
}
