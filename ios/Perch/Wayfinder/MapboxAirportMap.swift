import SwiftUI
@_spi(Experimental) import MapboxMaps
import LoungeKit

// MARK: Mapbox

struct MapboxAirportMap: View {
    let center: Coordinate
    let pins: [MapPin]
    let route: [Coordinate]?
    let snapped: Coordinate?
    let follow: Bool
    let onLongPress: ((Coordinate) -> Void)?
    @State private var viewport: Viewport

    init(center: Coordinate, pins: [MapPin], route: [Coordinate]?, snapped: Coordinate?, follow: Bool,
         onLongPress: ((Coordinate) -> Void)?) {
        self.center = center; self.pins = pins; self.route = route; self.snapped = snapped
        self.follow = follow; self.onLongPress = onLongPress
        _viewport = State(initialValue: follow ? .followPuck(zoom: 18.5) : .camera(center: center.cl, zoom: 16, pitch: 0))
    }

    var ornaments: OrnamentOptions {
        var o = OrnamentOptions()
        o.scaleBar.visibility = .hidden
        o.indoorSelector.visibility = .adaptive
        o.indoorSelector.position = .topTrailing
        o.indoorSelector.margins = CGPoint(x: 8, y: 60)
        return o
    }

    var body: some View {
        Map(viewport: $viewport) {
            Puck2D(bearing: .heading)
            if let route, route.count >= 2 {
                PolylineAnnotation(lineCoordinates: route.map(\.cl))
                    .lineColor(StyleColor(UIColor(Theme.accent)))
                    .lineWidth(5)
            }
            ForEvery(pins) { pin in
                MapViewAnnotation(coordinate: pin.coordinate) { PinLabel(pin: pin) }
                    .allowOverlap(true)
            }
            if let snapped {
                MapViewAnnotation(coordinate: snapped.cl) { SnappedDot() }
                    .allowOverlap(true)
            }
        }
        .mapStyle(.standard(showIndoor: true))
        .ornamentOptions(ornaments)
        .onMapLongPressGesture { ctx in
            onLongPress?(Coordinate(lat: ctx.coordinate.latitude, lon: ctx.coordinate.longitude))
        }
        .onChange(of: follow) { _, f in
            withViewportAnimation(.default(maxDuration: 1)) {
                viewport = f ? .followPuck(zoom: 18.5) : .camera(center: center.cl, zoom: 16, pitch: 0)
            }
        }
    }
}

