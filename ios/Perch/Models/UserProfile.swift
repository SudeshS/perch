import Foundation
import LoungeKit

/// Everything about the user that isn't a flight. Stored in UserDefaults as JSON.
struct UserProfile: Codable, Equatable {
    var heldPrograms: Set<String> = []
    var settings = PlannerSettings()
    /// Name as printed on tickets, used by the email importer to keep other people's bookings out.
    var legalName: String = ""
    /// Base URL of the import backend, e.g. https://perch-import.example.workers.dev
    var backendURL: String = ""
    /// Secret token for this user on the backend. Never shown in screenshots or logs.
    var importToken: String = ""
    /// The forwarding address the backend assigned, e.g. u-7f3k9q@import.example.com
    var importAddress: String = ""
    var hasOnboarded = false

    private static let key = "perch.profile.v1"

    static func load() -> UserProfile {
        guard let data = UserDefaults.standard.data(forKey: key),
              let p = try? JSONDecoder().decode(UserProfile.self, from: data) else { return UserProfile() }
        return p
    }

    func save() {
        if let data = try? JSONEncoder().encode(self) {
            UserDefaults.standard.set(data, forKey: Self.key)
        }
    }
}
