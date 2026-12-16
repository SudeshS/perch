import Foundation
import Observation
import LoungeKit

@MainActor
@Observable
final class AppState {
    var data: LoungeData
    var profile: UserProfile {
        didSet { profile.save() }
    }
    var lastImportError: String?

    init() {
        // The bundled data ships with the app, so this only fails if the build is broken.
        data = (try? LoungeData.bundled()) ?? LoungeData(dataVersion: "missing", airports: [], lounges: [], rules: [], programs: [], carriers: [])
        profile = UserProfile.load()
        if let cached = DataPackCache.load() { data = cached }
    }

    var planner: Planner {
        Planner(data: data, heldPrograms: profile.heldPrograms, settings: profile.settings)
    }

    /// Fetches a newer rules and lounge pack from the backend, if one is configured.
    func refreshData() async {
        guard let client = BackendClient(profile: profile) else { return }
        do {
            if let pack = try await client.fetchDataPack(currentVersion: data.dataVersion) {
                let fresh = try LoungeData.from(pack: pack)
                data = fresh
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
