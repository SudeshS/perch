import SwiftUI
import CoreLocation
import LoungeKit

/// A pin on the airport map.
struct MapPin: Identifiable, Hashable {
    enum Kind { case lounge, gate, start }
    let id: String
    let title: String
    let coordinate: CLLocationCoordinate2D
    let kind: Kind
    var highlighted = false

    static func == (a: MapPin, b: MapPin) -> Bool { a.id == b.id && a.highlighted == b.highlighted }
    func hash(into h: inout Hasher) { h.combine(id) }
}

extension Coordinate {
    var cl: CLLocationCoordinate2D { CLLocationCoordinate2D(latitude: lat, longitude: lon) }
}

/// The airport map: Mapbox Standard with the indoor airport layer when a token is set, otherwise
/// Apple Maps. Shows the live blue dot, lounge and gate pins and the walking route.
struct AirportMapView: View {
    let center: Coordinate
    let pins: [MapPin]
    let route: [Coordinate]?
    /// Snapped position along the route, drawn as a second dot when GPS is poor indoors.
    let snapped: Coordinate?
    var follow = false
    var onLongPress: ((Coordinate) -> Void)?
    /// Called with the gates, lounges and security areas the Mapbox indoor layer shows.
    var onIndoorFeatures: (([IndoorFeature]) -> Void)?

    var body: some View {
        switch MapProvider.current {
        case .mapbox:
            MapboxAirportMap(center: center, pins: pins, route: route, snapped: snapped, follow: follow,
                             onLongPress: onLongPress, onIndoorFeatures: onIndoorFeatures)
        case .appleFallback:
            AppleAirportMap(center: center, pins: pins, route: route, snapped: snapped, onLongPress: onLongPress)
        }
    }
}

struct PinLabel: View {
    let pin: MapPin
    var body: some View {
        VStack(spacing: 2) {
            Image(systemName: icon)
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 28, height: 28)
                .background(pin.highlighted ? Theme.accent : Theme.ink.opacity(0.75), in: Circle())
                .overlay(Circle().stroke(.white, lineWidth: 2))
            if pin.highlighted || pin.kind != .lounge {
                Text(pin.title).font(.caption2.weight(.semibold))
                    .padding(.horizontal, 5).padding(.vertical, 2)
                    .background(.white.opacity(0.9), in: Capsule())
            }
        }
    }
    var icon: String {
        switch pin.kind {
        case .lounge: return "sofa.fill"
        case .gate: return "airplane"
        case .start: return "figure.walk"
        }
    }
}

struct SnappedDot: View {
    var body: some View {
        Circle().fill(Theme.dot.opacity(0.35)).frame(width: 22, height: 22)
            .overlay(Circle().fill(Theme.dot).frame(width: 10, height: 10))
    }
}

