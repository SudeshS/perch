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
    let onIndoorFeatures: (([IndoorFeature]) -> Void)?
    @State private var viewport: Viewport

    /// Our own handle on Mapbox's indoor tileset, so its labels can be queried. The Standard style's
    /// copy lives inside a style import, which source queries can't reach.
    static let indoorSource = "perch-indoor"

    init(center: Coordinate, pins: [MapPin], route: [Coordinate]?, snapped: Coordinate?, follow: Bool,
         onLongPress: ((Coordinate) -> Void)?, onIndoorFeatures: (([IndoorFeature]) -> Void)?) {
        self.center = center; self.pins = pins; self.route = route; self.snapped = snapped
        self.follow = follow; self.onLongPress = onLongPress; self.onIndoorFeatures = onIndoorFeatures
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
        MapReader { proxy in
            map
                .onMapIdle { _ in readIndoorLabels(proxy.map) }
                .onChange(of: follow) { _, f in
                    withViewportAnimation(.default(maxDuration: 1)) {
                        viewport = f ? .followPuck(zoom: 18.5) : .camera(center: center.cl, zoom: 16, pitch: 0)
                    }
                }
        }
    }

    var map: MapboxMaps.Map {
        Map(viewport: $viewport) {
            // Invisible layer that keeps the indoor label tiles loaded for querying.
            VectorSource(id: Self.indoorSource).url("mapbox://mapbox.indoor-v3")
            CircleLayer(id: "perch-indoor-probe", source: Self.indoorSource)
                .sourceLayer("indoor_label")
                .circleRadius(1)
                .circleOpacity(0)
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
    }

    /// Reads gate, lounge and security labels from the indoor layer (schema seen in Dec 2026:
    /// shape_type "gate" with the gate name, type "airport_lounges", class "security").
    func readIndoorLabels(_ map: MapboxMap?) {
        guard let map, let onIndoorFeatures else { return }
        map.querySourceFeatures(for: Self.indoorSource,
                                options: SourceQueryOptions(sourceLayerIds: ["indoor_label"], filter: true)) { result in
            guard case .success(let found) = result else { return }
            var out: [IndoorFeature] = []
            for q in found {
                let feature = q.queriedFeature.feature
                guard case .point(let p) = feature.geometry,
                      let props = feature.properties?.turfRawValue as? [String: Any],
                      let name = props["name"] as? String else { continue }
                let kind: IndoorFeature.Kind?
                if props["shape_type"] as? String == "gate" { kind = .gate }
                else if props["type"] as? String == "airport_lounges" { kind = .lounge }
                else if props["class"] as? String == "security" { kind = .security }
                else { kind = nil }
                if let kind {
                    out.append(IndoorFeature(kind: kind, name: name,
                                             coordinate: Coordinate(lat: p.coordinates.latitude, lon: p.coordinates.longitude),
                                             source: "Mapbox"))
                }
            }
            // Tiles repeat features across edges; keep one per kind and name.
            var seen = Set<String>()
            let unique = out.filter { seen.insert("\($0.kind.rawValue)|\($0.name)|\(Int($0.coordinate.lat * 1e4))").inserted }
            DispatchQueue.main.async { onIndoorFeatures(unique) }
        }
    }
}

