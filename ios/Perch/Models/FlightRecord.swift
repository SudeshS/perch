import Foundation
import SwiftData
import LoungeKit

/// A flight saved on the phone, from manual entry or email import.
@Model
final class FlightRecord {
    enum Source: String, Codable { case manual, email }

    @Attribute(.unique) var id: UUID
    var marketingCarrier: String
    var operatingCarrier: String?
    var flightNumber: String
    var origin: String
    var destination: String
    var scheduledDeparture: Date
    var scheduledArrival: Date?
    var boardingTime: Date?
    var departureTerminal: String?
    var departureGate: String?
    var arrivalTerminal: String?
    var arrivalGate: String?
    var cabinRaw: String
    var isInternational: Bool
    var confirmationCode: String?
    var sourceRaw: String
    /// Id of the booking on the import backend, to avoid importing it twice.
    var remoteId: String?
    var createdAt: Date

    init(marketingCarrier: String, flightNumber: String, origin: String, destination: String,
         scheduledDeparture: Date, cabin: Cabin = .economy, source: Source = .manual) {
        id = UUID()
        self.marketingCarrier = marketingCarrier.uppercased()
        self.flightNumber = flightNumber
        self.origin = origin.uppercased()
        self.destination = destination.uppercased()
        self.scheduledDeparture = scheduledDeparture
        cabinRaw = cabin.rawValue
        isInternational = false
        sourceRaw = source.rawValue
        createdAt = .now
    }

    var cabin: Cabin {
        get { Cabin(rawValue: cabinRaw) ?? .economy }
        set { cabinRaw = newValue.rawValue }
    }

    var source: Source { Source(rawValue: sourceRaw) ?? .manual }

    var ident: String { "\(marketingCarrier) \(flightNumber)" }

    var leg: FlightLeg {
        FlightLeg(marketingCarrier: marketingCarrier, operatingCarrier: operatingCarrier, flightNumber: flightNumber,
                  origin: origin, destination: destination, scheduledDeparture: scheduledDeparture,
                  scheduledArrival: scheduledArrival, boardingTime: boardingTime,
                  departureTerminal: departureTerminal, departureGate: departureGate,
                  arrivalTerminal: arrivalTerminal, arrivalGate: arrivalGate,
                  cabin: cabin, isInternational: isInternational)
    }
}

extension Array where Element == FlightRecord {
    /// The flight that arrives at this flight's origin shortly before it (a connection), if any.
    /// A layover under 24 hours counts as a connection, matching how lounge programs treat it.
    func inbound(to flight: FlightRecord) -> FlightRecord? {
        filter { other in
            other.id != flight.id && other.destination == flight.origin &&
            (other.scheduledArrival ?? other.scheduledDeparture) < flight.scheduledDeparture &&
            flight.scheduledDeparture.timeIntervalSince(other.scheduledArrival ?? other.scheduledDeparture) < 24 * 3600
        }
        .max { $0.scheduledDeparture < $1.scheduledDeparture }
    }
}
