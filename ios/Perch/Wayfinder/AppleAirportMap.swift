import SwiftUI
import MapKit
import LoungeKit

// MARK: Apple Maps fallback (no indoor detail)

struct AppleAirportMap: View {
    let center: Coordinate
    let pins: [MapPin]
    let route: [Coordinate]?
    let snapped: Coordinate?
    let onLongPress: ((Coordinate) -> Void)?
    @State private var position: MapCameraPosition

    init(center: Coordinate, pins: [MapPin], route: [Coordinate]?, snapped: Coordinate?, onLongPress: ((Coordinate) -> Void)?) {
        self.center = center; self.pins = pins; self.route = route; self.snapped = snapped; self.onLongPress = onLongPress
        _position = State(initialValue: .camera(MapCamera(centerCoordinate: center.cl, distance: 2500)))
    }

    var body: some View {
        MapReader { proxy in
            Map(position: $position) {
                UserAnnotation()
                if let route, route.count >= 2 {
                    MapPolyline(coordinates: route.map(\.cl)).stroke(Theme.accent, lineWidth: 5)
                }
                ForEach(pins) { pin in
                    Annotation("", coordinate: pin.coordinate) { PinLabel(pin: pin) }
                }
                if let snapped { Annotation("", coordinate: snapped.cl) { SnappedDot() } }
            }
            .gesture(LongPressGesture(minimumDuration: 0.6).sequenced(before: SpatialTapGesture()).onEnded { value in
                if case .second(true, let tap?) = value, let c = proxy.convert(tap.location, from: .local) {
                    onLongPress?(Coordinate(lat: c.latitude, lon: c.longitude))
                }
            })
        }
    }
}
