import Foundation

// MARK: - Confidence and provenance

/// How sure we are about a piece of data. Shown in the app next to rules,
/// lounge locations and walking times so the user knows what to double-check.
public enum Confidence: String, Codable, Sendable, Comparable {
    case low, medium, high

    private var rank: Int {
        switch self {
        case .low: return 0
        case .medium: return 1
        case .high: return 2
        }
    }

    public static func < (lhs: Confidence, rhs: Confidence) -> Bool { lhs.rank < rhs.rank }
}

public struct SourceRef: Codable, Hashable, Sendable {
    public var title: String
    public var url: String
}

// MARK: - Programs (what the user holds)

public enum ProgramCategory: String, Codable, Sendable, CaseIterable {
    case creditCard
    case loungeNetwork
    case airlineMembership
    case airlineStatus
    case allianceStatus
}

/// Something a user can hold: a credit card, a lounge membership, an airline status.
/// Holding a program can automatically imply others (Amex Platinum implies Priority Pass Select).
public struct Program: Codable, Identifiable, Hashable, Sendable {
    public var id: String
    public var name: String
    public var category: ProgramCategory
    public var issuer: String?
    /// Other programs this one includes, e.g. amex_platinum -> priority_pass_select_amex.
    public var includes: [String]?
    /// Airline that owns a status program (IATA code), used for status-based rules.
    public var airline: String?
    public var notes: String?
}

// MARK: - Flights

public enum Cabin: String, Codable, Sendable, CaseIterable, Comparable {
    case basicEconomy, economy, premiumEconomy, business, first

    private var rank: Int {
        switch self {
        case .basicEconomy: return 0
        case .economy: return 1
        case .premiumEconomy: return 2
        case .business: return 3
        case .first: return 4
        }
    }

    public static func < (lhs: Cabin, rhs: Cabin) -> Bool { lhs.rank < rhs.rank }

    public var displayName: String {
        switch self {
        case .basicEconomy: return "Basic Economy"
        case .economy: return "Economy"
        case .premiumEconomy: return "Premium Economy"
        case .business: return "Business"
        case .first: return "First"
        }
    }
}

/// One flight leg, as the planner needs it. The app's persisted flight model maps onto this.
public struct FlightLeg: Codable, Hashable, Sendable {
    public var marketingCarrier: String   // IATA, e.g. "DL"
    public var operatingCarrier: String?  // IATA; nil means same as marketing
    public var flightNumber: String       // e.g. "1234"
    public var origin: String             // IATA airport
    public var destination: String
    public var scheduledDeparture: Date
    public var scheduledArrival: Date?
    public var boardingTime: Date?        // nil -> estimated from departure
    public var departureTerminal: String?
    public var departureGate: String?
    public var arrivalTerminal: String?
    public var arrivalGate: String?
    public var cabin: Cabin
    public var isInternational: Bool

    public init(marketingCarrier: String, operatingCarrier: String? = nil, flightNumber: String,
                origin: String, destination: String, scheduledDeparture: Date, scheduledArrival: Date? = nil,
                boardingTime: Date? = nil, departureTerminal: String? = nil, departureGate: String? = nil,
                arrivalTerminal: String? = nil, arrivalGate: String? = nil,
                cabin: Cabin = .economy, isInternational: Bool = false) {
        self.marketingCarrier = marketingCarrier
        self.operatingCarrier = operatingCarrier
        self.flightNumber = flightNumber
        self.origin = origin
        self.destination = destination
        self.scheduledDeparture = scheduledDeparture
        self.scheduledArrival = scheduledArrival
        self.boardingTime = boardingTime
        self.departureTerminal = departureTerminal
        self.departureGate = departureGate
        self.arrivalTerminal = arrivalTerminal
        self.arrivalGate = arrivalGate
        self.cabin = cabin
        self.isInternational = isInternational
    }

    public var operating: String { operatingCarrier ?? marketingCarrier }
    public var displayIdent: String { "\(marketingCarrier) \(flightNumber)" }
}

// MARK: - Lounges

public struct HoursRange: Codable, Hashable, Sendable {
    /// Days the range applies to, 1 = Sunday ... 7 = Saturday (Calendar weekday). nil = every day.
    public var days: [Int]?
    /// Local time "HH:mm". A close earlier than open means it closes after midnight.
    public var open: String
    public var close: String
}

public enum LoungeStatus: String, Codable, Sendable {
    case open, temporarilyClosed, comingSoon
}

public struct Lounge: Codable, Identifiable, Hashable, Sendable {
    public var id: String
    public var airport: String
    public var name: String
    /// Brand family used by access rules, e.g. "centurion", "priority_pass", "delta_sky_club".
    /// A lounge can belong to several (a Priority Pass lounge that is also an airline lounge).
    public var networks: [String]
    public var terminal: String
    public var node: String               // node id in the airport graph
    public var locationText: String
    public var hours: [HoursRange]?       // nil = unknown
    public var status: LoungeStatus
    /// Priority Pass hours when the program is not accepted, local "HH:mm" ranges.
    public var restrictedWindows: [RestrictedWindow]?
    /// Extra conditions specific to this lounge, e.g. international departures only.
    public var conditions: LoungeConditions?
    public var notes: String?
    public var amenities: Amenities?
    public var confidence: Confidence
    public var lastVerified: String       // ISO date the data was last checked
    public var sources: [SourceRef]
}

/// What a lounge offers, using the labels the Amex lounge finder shows ("Premium Food", "Showers", ...).
public struct Amenities: Codable, Hashable, Sendable {
    public enum FoodLevel: String, Codable, Sendable {
        case premium, meals, snacks, none, unknown

        public var displayName: String {
            switch self {
            case .premium: return "Premium food"
            case .meals: return "Full meals"
            case .snacks: return "Snacks and light bites"
            case .none: return "No food"
            case .unknown: return "Food not listed"
            }
        }
    }
    public var items: [String]
    public var food: FoodLevel
    public var confidence: Confidence
    public var note: String?
}

public struct RestrictedWindow: Codable, Hashable, Sendable {
    public var network: String
    public var from: String
    public var to: String
    public var note: String?
}

public struct LoungeConditions: Codable, Hashable, Sendable {
    public var internationalOnly: Bool?
    /// Gate prefixes the departure must be from (e.g. ["A"] for SFO Golden Gate Lounge).
    public var departureGatePrefixes: [String]?
    public var maxStayMinutes: Int?
    /// Lounge-specific entry limit that is stricter than the program's (The Club SFO: 150).
    public var maxMinutesBeforeDeparture: Int?
}

// MARK: - Access rules

/// One way into lounges of a network. Rules are data, not code, so new programs ship as a JSON update.
public struct AccessRule: Codable, Identifiable, Hashable, Sendable {
    public var id: String
    public var network: String
    /// Any one of these programs qualifies (after expanding `includes`).
    public var grantedBy: [String]
    /// Human label for the card UI, e.g. "Amex Platinum".
    public var label: String
    public var flight: FlightConditions?
    public var window: TimeWindow?
    public var guests: GuestPolicy?
    public var entryFeeUSD: Double?
    public var visitLimit: VisitLimit?
    public var notes: String?
    public var confidence: Confidence
    public var lastVerified: String
    public var sources: [SourceRef]
}

public struct FlightConditions: Codable, Hashable, Sendable {
    /// Flight must be operated by one of these carriers (IATA).
    public var operatingCarriers: [String]?
    /// Flight must be marketed OR operated by one of these carriers.
    public var marketedOrOperatedBy: [String]?
    /// Flight must be on one of these alliances (resolved via carriers.json).
    public var alliances: [String]?
    public var minimumCabin: Cabin?
    public var excludeBasicEconomy: Bool?
    public var internationalOnly: Bool?
}

public struct TimeWindow: Codable, Hashable, Sendable {
    /// Earliest entry before scheduled departure, minutes. nil = no limit.
    public var beforeDepartureMinutes: Int?
    /// Earliest entry before the connecting flight when on a layover.
    public var connectionMinutes: Int?
    /// Whether entry is allowed after arriving with no onward flight.
    public var arrivalAllowed: Bool?
}

public struct GuestPolicy: Codable, Hashable, Sendable {
    public var maxGuests: Int?
    public var freeGuests: Int?
    public var adultFeeUSD: Double?
    public var childFeeUSD: Double?
    public var note: String?
}

public struct VisitLimit: Codable, Hashable, Sendable {
    public var visits: Int
    public var period: String   // human text, e.g. "per Feb–Jan year"
}

// MARK: - Carriers

public struct Carrier: Codable, Hashable, Sendable {
    public var code: String
    public var name: String
    public var alliance: String?
}
