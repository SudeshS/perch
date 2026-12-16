import Foundation
import Observation
import LoungeKit

@MainActor
@Observable
final class AppState {
    /// Bundled or downloaded data, before hand-placed map pins are applied.
    private var baseData: LoungeData
    /// What the app uses: `baseData` with map pins applied.
    private(set) var data: LoungeData
    /// Labels read from Mapbox's indoor layer on screen, per airport. Memory only: Mapbox's terms
    /// don't allow storing their data, so this is rebuilt each time the map shows.
    private(set) var liveFeatures: [String: [IndoorFeature]] = [:]
    var pins: PinStore {
        didSet { pins.save(); rebuild() }
    }
    var profile: UserProfile {
        didSet { profile.save() }
    }
    var lastImportError: String?

    init() {
        // The bundled data ships with the app, so this only fails if the build is broken.
        var base = (try? LoungeData.bundled()) ?? LoungeData(dataVersion: "missing", airports: [], lounges: [], rules: [], programs: [], carriers: [])
        if let cached = DataPackCache.load() { base = cached }
        baseData = base
        data = base
        profile = UserProfile.load()
        pins = PinStore.load()
        rebuild()
    }

    private func rebuild() {
        var d = baseData
        for (code, f) in liveFeatures {
            if let a = d.airports[code] {
                d.applyPlacements(IndoorMatcher.place(airport: a, lounges: d.lounges, features: f), airport: code)
            }
        }
        pins.apply(to: &d)
        data = d
    }

    func setLiveFeatures(_ f: [IndoorFeature], airport code: String) {
        guard f != liveFeatures[code] ?? [] else { return }
        liveFeatures[code] = f
        rebuild()
    }

    /// Exact position of a gate: bundled OpenStreetMap first, then the live Mapbox layer.
    func gateFeature(_ gate: String?, airport code: String) -> IndoorFeature? {
        IndoorMatcher.gate(gate, in: data.airports[code]?.features ?? [])
            ?? IndoorMatcher.gate(gate, in: liveFeatures[code] ?? [])
    }

    var planner: Planner {
        Planner(data: data, heldPrograms: profile.heldPrograms, settings: profile.settings)
    }

    /// Fetches a newer rules and lounge pack from the backend, if one is configured.
    func refreshData() async {
        guard let client = BackendClient(profile: profile) else { return }
        do {
            if let pack = try await client.fetchDataPack(currentVersion: data.dataVersion) {
                baseData = try LoungeData.from(pack: pack)
                rebuild()
                DataPackCache.save(pack)
            }
        } catch {
            // Keep the data we have; the bundled copy is always usable offline.
        }
    }
}

enum DataPackCache {
    static var url: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("datapack.json")
    }

    static func load() -> LoungeData? {
        guard let d = try? Data(contentsOf: url) else { return nil }
        return try? LoungeData.from(pack: d)
    }

    static func save(_ d: Data) {
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? d.write(to: url, options: .atomic)
    }
}
