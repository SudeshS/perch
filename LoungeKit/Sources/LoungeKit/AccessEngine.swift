import Foundation

/// Where the traveller is in their trip. Connection windows (Centurion's 5 hours) only apply on a layover.
public enum TripContext: Hashable, Sendable {
    case departing
    case connecting
}

/// One way the user qualifies for a lounge.
public struct AccessOption: Hashable, Sendable {
    public var rule: AccessRule
    public var network: String
    /// Earliest time the rule lets the user in, or nil if there is no time limit.
    public var windowOpens: Date?

    public var summary: String {
        var parts: [String] = []
        if let fee = rule.entryFeeUSD { parts.append("Entry $\(Int(fee))") } else { parts.append("Free with \(rule.label)") }
        if let g = rule.guests {
            if let free = g.freeGuests, free > 0 {
                parts.append("\(free) free guest\(free == 1 ? "" : "s")")
            } else if let adult = g.adultFeeUSD {
                parts.append("guests $\(Int(adult)) each")
            }
        }
        if let v = rule.visitLimit { parts.append("\(v.visits) visits \(v.period)") }
        return parts.joined(separator: ", ")
    }
}

public enum AccessDecision: Hashable, Sendable {
    case eligible(AccessOption)
    case notEligible(reason: String)

    public var option: AccessOption? {
        if case .eligible(let o) = self { return o }
        return nil
    }
}

public struct AccessEngine: Sendable {
    public let data: LoungeData
    public let heldPrograms: Set<String>

    public init(data: LoungeData, heldPrograms: Set<String>) {
        self.data = data
        self.heldPrograms = data.expand(heldPrograms)
    }

    public func decide(lounge: Lounge, flight: FlightLeg, context: TripContext) -> AccessDecision {
        switch lounge.status {
        case .temporarilyClosed: return .notEligible(reason: "Temporarily closed")
        case .comingSoon: return .notEligible(reason: "Not open yet")
        case .open: break
        }
        if let c = lounge.conditions {
            if c.internationalOnly == true && !flight.isInternational {
                return .notEligible(reason: "International departures only")
            }
            if let prefixes = c.departureGatePrefixes, let gate = flight.departureGate.flatMap(ParsedGate.init),
               !prefixes.contains(where: { $0.caseInsensitiveCompare(gate.prefix) == .orderedSame }) {
                return .notEligible(reason: "Only for flights leaving from gates \(prefixes.joined(separator: ", "))")
            }
        }

        var options: [AccessOption] = []
        var reasons: [String] = []
        var heldAny = false
        for rule in data.rules where lounge.networks.contains(rule.network) {
            let cabinBased = rule.grantedBy.isEmpty
            if !cabinBased {
                guard !heldPrograms.isDisjoint(with: rule.grantedBy) else { continue }
                heldAny = true
            }
            if let why = flightFailure(rule.flight, flight) {
                if !cabinBased { reasons.append("\(rule.label): \(why)") }
                continue
            }
            var opens = windowOpens(rule.window, flight: flight, context: context)
            if let m = lounge.conditions?.maxMinutesBeforeDeparture {
                let loungeOpens = flight.scheduledDeparture.addingTimeInterval(-Double(m) * 60)
                opens = max(opens ?? loungeOpens, loungeOpens)
            }
            options.append(AccessOption(rule: rule, network: rule.network, windowOpens: opens))
        }
        if let best = options.min(by: Self.better) { return .eligible(best) }
        if !heldAny && reasons.isEmpty { return .notEligible(reason: "None of your programs get you in") }
        return .notEligible(reason: reasons.first ?? "Not eligible on this flight")
    }

    /// Prefer the option that lets you in earliest, then the one without an entry fee.
    static func better(_ a: AccessOption, _ b: AccessOption) -> Bool {
        let wa = a.windowOpens ?? .distantPast, wb = b.windowOpens ?? .distantPast
        if wa != wb { return wa < wb }
        return (a.rule.entryFeeUSD ?? 0) < (b.rule.entryFeeUSD ?? 0)
    }

    func windowOpens(_ window: TimeWindow?, flight: FlightLeg, context: TripContext) -> Date? {
        guard let window else { return nil }
        let minutes: Int?
        switch context {
        case .connecting: minutes = window.connectionMinutes ?? window.beforeDepartureMinutes
        case .departing: minutes = window.beforeDepartureMinutes
        }
        guard let minutes else { return nil }
        return flight.scheduledDeparture.addingTimeInterval(-Double(minutes) * 60)
    }

    func flightFailure(_ c: FlightConditions?, _ f: FlightLeg) -> String? {
        guard let c else { return nil }
        if let ops = c.operatingCarriers, !ops.contains(f.operating.uppercased()) {
            return "needs a flight operated by \(ops.joined(separator: "/"))"
        }
        if let any = c.marketedOrOperatedBy,
           !any.contains(f.marketingCarrier.uppercased()) && !any.contains(f.operating.uppercased()) {
            return "needs a \(any.map { data.carriers[$0]?.name ?? $0 }.joined(separator: "/")) flight"
        }
        if let alliances = c.alliances {
            let a = data.alliance(of: f.operating) ?? data.alliance(of: f.marketingCarrier)
            if a == nil || !alliances.contains(a!) {
                return "needs a \(alliances.map(Self.allianceName).joined(separator: "/")) flight"
            }
        }
        if c.internationalOnly == true && !f.isInternational { return "international flights only" }
        if let min = c.minimumCabin, f.cabin < min { return "needs \(min.displayName) or higher" }
        if c.excludeBasicEconomy == true && f.cabin == .basicEconomy { return "not with Basic Economy" }
        return nil
    }

    static func allianceName(_ id: String) -> String {
        switch id {
        case "star": return "Star Alliance"
        case "skyteam": return "SkyTeam"
        case "oneworld": return "oneworld"
        default: return id
        }
    }
}
