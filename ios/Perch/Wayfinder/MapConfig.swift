import Foundation

/// Which map draws the airport. Mapbox needs a public token in Config/Secrets.xcconfig;
/// without one the app falls back to Apple Maps, which has no indoor airport detail for third-party apps.
enum MapProvider {
    case mapbox
    case appleFallback

    static var current: MapProvider {
        let token = Bundle.main.object(forInfoDictionaryKey: "MBXAccessToken") as? String ?? ""
        return token.hasPrefix("pk.") ? .mapbox : .appleFallback
    }
}
