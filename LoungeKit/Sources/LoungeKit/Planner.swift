import Foundation

public struct PlannerSettings: Codable, Hashable, Sendable {
    /// Extra minutes kept in hand before boarding.
    public var bufferMinutes: Int = 5
    /// Centurion is pinned first only when it gives at least this many minutes.
    public var minimumPreferredMinutes: Int = 20
    /// Networks pinned to the top, in order, when usable. The default pins Centurion first.
    public var preferredNetworks: [String] = ["centurion"]
    /// Used when the flight has no boarding time: departure minus this.
    public var boardingLeadMinutes: Int = 40
    public var boardingLeadMinutesInternational: Int = 50

    public init() {}
}

public enum StartPoint: Hashable, Sendable {
    /// A graph node: a checkpoint you just cleared, or your arrival gate on a connection.
    case node(String)
    case gate(String, terminal: String?)
}

public enum PlanStatus: Hashable, Sendable {
    /// You can go now and stay `usableMinutes`.
    case usable
    /// Eligible, but entry (rule window or opening hours) starts later.
    case opensLater(Date)
    /// Eligible but there's no time left once walking is counted.
    case noTime
    case closed(reason: String)
    case notEligible(reason: String)

    public var isEligible: Bool {
        switch self {
        case .usable, .opensLater, .noTime: return true
        case .closed, .notEligible: return false
        }
    }
}

public struct LoungePlan: Identifiable, Hashable, Sendable {
    public var lounge: Lounge
    public var status: PlanStatus
    public var access: AccessOption?
    public var routeThere: Route?
    public var routeToGate: Route?
    public var arriveAt: Date?
    public var enterAt: Date?
    public var leaveBy: Date?
    public var usableMinutes: Int
    public var isPreferred: Bool
    public var warnings: [String]

    public var id: String { lounge.id }
    public var walkThereMinutes: Int? { routeThere.map { Int($0.minutes.rounded()) } }
    public var walkToGateMinutes: Int? { routeToGate.map { Int($0.minutes.rounded()) } }
}

public struct AirportPlan: Sendable {
    public var airport: Airport
    public var flight: FlightLeg
    public var boardingTime: Date
    public var boardingIsEstimated: Bool
    public var gateKnown: Bool
    /// Lounges you can use, best first.
    public var options: [LoungePlan]
    /// Lounges you can't use on this flight, with the reason.
    public var unavailable: [LoungePlan]
}

public struct Planner: Sendable {
    public let data: LoungeData
    public let engine: AccessEngine
    public var settings: PlannerSettings

    public init(data: LoungeData, heldPrograms: Set<String>, settings: PlannerSettings = PlannerSettings()) {
        self.data = data
        self.engine = AccessEngine(data: data, heldPrograms: heldPrograms)
        self.settings = settings
    }

    public func boardingTime(for f: FlightLeg) -> (Date, estimated: Bool) {
        if let b = f.boardingTime { return (b, false) }
        let lead = f.isInternational ? settings.boardingLeadMinutesInternational : settings.boardingLeadMinutes
        return (f.scheduledDeparture.addingTimeInterval(-Double(lead) * 60), true)
    }

    public func plan(flight: FlightLeg, context: TripContext, start: StartPoint, now: Date) -> AirportPlan? {
        guard let airport = data.airports[flight.origin.uppercased()] else { return nil }
        let graph = WalkGraph(airport: airport)
        let (boarding, estimated) = boardingTime(for: flight)

        let startNode: AirportNode? = {
            switch start {
            case .node(let id): return airport.node(id)
            case .gate(let g, let t): return airport.node(forGate: g, terminal: t) ?? airport.defaultNode(forTerminal: t)
            }
        }()
        let gateNode = airport.node(forGate: flight.departureGate, terminal: flight.departureTerminal)
        // Without a gate, measure to the departure terminal's checkpoint as a rough stand-in.
        let targetNode = gateNode ?? airport.defaultNode(forTerminal: flight.departureTerminal)

        var options: [LoungePlan] = []
        var unavailable: [LoungePlan] = []
        for lounge in data.lounges(at: airport.code) {
            let p = planOne(lounge: lounge, flight: flight, context: context, graph: graph,
                            start: startNode, target: targetNode, gateKnown: gateNode != nil,
                            boarding: boarding, now: now)
            if p.status.isEligible { options.append(p) } else { unavailable.append(p) }
        }
        options.sort(by: rank)
        unavailable.sort { $0.lounge.name < $1.lounge.name }
        return AirportPlan(airport: airport, flight: flight, boardingTime: boarding, boardingIsEstimated: estimated,
                           gateKnown: gateNode != nil, options: options, unavailable: unavailable)
    }

    func planOne(lounge: Lounge, flight: FlightLeg, context: TripContext, graph: WalkGraph,
                 start: AirportNode?, target: AirportNode?, gateKnown: Bool,
                 boarding: Date, now: Date) -> LoungePlan {
        var plan = LoungePlan(lounge: lounge, status: .noTime, access: nil, routeThere: nil, routeToGate: nil,
                              arriveAt: nil, enterAt: nil, leaveBy: nil, usableMinutes: 0, isPreferred: false, warnings: [])
        let decision = engine.decide(lounge: lounge, flight: flight, context: context)
        guard case .eligible(let option) = decision else {
            if case .notEligible(let reason) = decision {
                plan.status = lounge.status == .open ? .notEligible(reason: reason) : .closed(reason: reason)
            }
            return plan
        }
        plan.access = option
        plan.isPreferred = settings.preferredNetworks.contains(option.network)

        if let start { plan.routeThere = graph.route(from: start.id, to: lounge.node) }
        if let target { plan.routeToGate = graph.route(from: lounge.node, to: target.id) }
        let walkThere = plan.routeThere?.minutes ?? 0
        let walkToGate = plan.routeToGate?.minutes ?? 0

        if plan.routeThere?.needsRescreening == true || plan.routeToGate?.needsRescreening == true {
            plan.warnings.append("You'll need to leave security and clear it again")
        }
        if plan.routeThere?.changesTerminal == true || plan.routeToGate?.changesTerminal == true {
            plan.warnings.append("In a different terminal from your gate")
        }
        if !gateKnown { plan.warnings.append("Gate not known yet; walk to gate is a guess") }
        if start == nil { plan.warnings.append("Starting point unknown; walk there not counted") }
        if lounge.confidence == .low { plan.warnings.append("Lounge details are unverified") }
        if let n = lounge.notes { plan.warnings.append(n) }

        let arrive = now.addingTimeInterval(walkThere * 60)
        let leaveBy = boarding.addingTimeInterval(-(walkToGate + Double(settings.bufferMinutes)) * 60)
        plan.arriveAt = arrive
        plan.leaveBy = leaveBy

        var earliest = arrive
        if let w = option.windowOpens, w > earliest { earliest = w }

        // Intersect [earliest, leaveBy] with opening hours minus program-restricted windows.
        let tz = graph.airport.tz
        var intervals = HoursMath.openIntervals(lounge.hours, around: earliest, until: leaveBy, tz: tz)
        let restricted = (lounge.restrictedWindows ?? []).filter { $0.network == option.network }
        if !restricted.isEmpty {
            let blocks = HoursMath.intervals(for: restricted.map { HoursRange(days: nil, open: $0.from, close: $0.to) },
                                             around: earliest, until: leaveBy, tz: tz)
            intervals = HoursMath.subtract(blocks, from: intervals)
        }
        guard let slot = HoursMath.firstSlot(in: intervals, from: earliest, to: leaveBy) else {
            plan.status = .noTime
            if leaveBy > earliest { plan.warnings.append("Closed (or not open to your program) during your window") }
            return plan
        }
        var end = slot.end
        if let maxStay = lounge.conditions?.maxStayMinutes {
            end = min(end, slot.start.addingTimeInterval(Double(maxStay) * 60))
        }
        plan.enterAt = slot.start
        plan.usableMinutes = max(0, Int((end.timeIntervalSince(slot.start) / 60).rounded(.down)))
        if plan.usableMinutes <= 0 {
            plan.status = .noTime
        } else if slot.start > arrive.addingTimeInterval(60) {
            plan.status = .opensLater(slot.start)
        } else {
            plan.status = .usable
        }
        return plan
    }

    /// Preferred networks (Centurion) first when they give enough time, then by usable minutes.
    func rank(_ a: LoungePlan, _ b: LoungePlan) -> Bool {
        func tier(_ p: LoungePlan) -> Int {
            switch p.status {
            case .usable, .opensLater:
                if p.isPreferred && p.usableMinutes >= settings.minimumPreferredMinutes { return 0 }
                return 1
            default: return 2
            }
        }
        let ta = tier(a), tb = tier(b)
        if ta != tb { return ta < tb }
        if ta == 0, let na = a.access?.network, let nb = b.access?.network, na != nb {
            let ia = settings.preferredNetworks.firstIndex(of: na) ?? .max
            let ib = settings.preferredNetworks.firstIndex(of: nb) ?? .max
            if ia != ib { return ia < ib }
        }
        if a.usableMinutes != b.usableMinutes { return a.usableMinutes > b.usableMinutes }
        return (a.walkThereMinutes ?? .max) < (b.walkThereMinutes ?? .max)
    }
}

// MARK: - Hours

enum HoursMath {
    /// Open intervals of a lounge covering [from, until]. Unknown hours count as always open.
    static func openIntervals(_ hours: [HoursRange]?, around from: Date, until: Date, tz: TimeZone) -> [DateInterval] {
        guard let hours, !hours.isEmpty else {
            return until > from ? [DateInterval(start: from, end: until)] : []
        }
        return intervals(for: hours, around: from, until: until, tz: tz)
    }

    /// Concrete intervals for daily ranges, for every local day touching [from - 1 day, until].
    static func intervals(for ranges: [HoursRange], around from: Date, until: Date, tz: TimeZone) -> [DateInterval] {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = tz
        var result: [DateInterval] = []
        var day = cal.startOfDay(for: from.addingTimeInterval(-86_400))
        let lastDay = cal.startOfDay(for: max(until, from))
        while day <= lastDay {
            let weekday = cal.component(.weekday, from: day)
            for r in ranges where r.days?.contains(weekday) ?? true {
                guard let open = time(r.open, on: day, cal), var close = time(r.close, on: day, cal) else { continue }
                if close <= open { close = cal.date(byAdding: .day, value: 1, to: close) ?? close }
                if r.close == "23:59" { close = close.addingTimeInterval(60) }
                result.append(DateInterval(start: open, end: close))
            }
            guard let next = cal.date(byAdding: .day, value: 1, to: day) else { break }
            day = next
        }
        return merge(result)
    }

    static func time(_ hhmm: String, on day: Date, _ cal: Calendar) -> Date? {
        let parts = hhmm.split(separator: ":").compactMap { Int($0) }
        guard parts.count == 2 else { return nil }
        return cal.date(bySettingHour: parts[0], minute: parts[1], second: 0, of: day)
    }

    static func merge(_ xs: [DateInterval]) -> [DateInterval] {
        let sorted = xs.sorted { $0.start < $1.start }
        var out: [DateInterval] = []
        for x in sorted {
            if let last = out.last, x.start <= last.end {
                out[out.count - 1] = DateInterval(start: last.start, end: max(last.end, x.end))
            } else {
                out.append(x)
            }
        }
        return out
    }

    static func subtract(_ blocks: [DateInterval], from xs: [DateInterval]) -> [DateInterval] {
        var current = xs
        for b in blocks {
            var next: [DateInterval] = []
            for x in current {
                if b.end <= x.start || b.start >= x.end { next.append(x); continue }
                if b.start > x.start { next.append(DateInterval(start: x.start, end: b.start)) }
                if b.end < x.end { next.append(DateInterval(start: b.end, end: x.end)) }
            }
            current = next
        }
        return current
    }

    /// The first piece of [from, to] inside the intervals.
    static func firstSlot(in xs: [DateInterval], from: Date, to: Date) -> DateInterval? {
        guard to > from else { return nil }
        for x in xs.sorted(by: { $0.start < $1.start }) {
            let s = max(x.start, from), e = min(x.end, to)
            if e > s { return DateInterval(start: s, end: e) }
        }
        return nil
    }
}
