import Foundation
import MapboxMaps
import LoungeKit

/// Downloads an airport's map tiles to the phone before the trip, so the map opens instantly and
/// works on bad terminal Wi-Fi. Mapbox's terms allow this on-device cache; tiles can't be bundled
/// in the app or shared between users, so each phone fetches its own copy (once per region).
@MainActor
final class OfflineAirports {
    static let shared = OfflineAirports()
    private let offline = OfflineManager()
    private var inFlight: Set<String> = []
    private var cancelables: [Cancelable] = []

    func prefetch(_ airport: Airport) {
        guard MapProvider.current == .mapbox, let c = airport.center, !inFlight.contains(airport.code) else { return }
        inFlight.insert(airport.code)
        let id = "airport-\(airport.code)"
        let style = StyleURI.standard
        if let packOptions = StylePackLoadOptions(glyphsRasterizationMode: .ideographsRasterizedLocally, metadata: ["airport": airport.code]) {
            cancelables.append(offline.loadStylePack(for: style, loadOptions: packOptions) { _ in })
        }
        let descriptor = offline.createTilesetDescriptor(for: TilesetDescriptorOptions(styleURI: style, zoomRange: 14...19, tilesets: nil))
        // About 2 km around the terminals.
        let d = 0.012
        let box = Polygon([[
            CLLocationCoordinate2D(latitude: c.lat - d, longitude: c.lon - d * 1.3),
            CLLocationCoordinate2D(latitude: c.lat - d, longitude: c.lon + d * 1.3),
            CLLocationCoordinate2D(latitude: c.lat + d, longitude: c.lon + d * 1.3),
            CLLocationCoordinate2D(latitude: c.lat + d, longitude: c.lon - d * 1.3),
            CLLocationCoordinate2D(latitude: c.lat - d, longitude: c.lon - d * 1.3),
        ]])
        guard let options = TileRegionLoadOptions(geometry: .polygon(box), descriptors: [descriptor],
                                                  metadata: ["airport": airport.code], acceptExpired: true) else { return }
        cancelables.append(TileStore.default.loadTileRegion(forId: id, loadOptions: options) { _ in } completion: { [weak self] _ in
            Task { @MainActor in self?.inFlight.remove(airport.code) }
        })
    }
}
