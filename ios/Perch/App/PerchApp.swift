import SwiftUI
import SwiftData

@main
struct PerchApp: App {
    @State private var state = AppState()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(state)
                .task { await state.refreshData() }
        }
        .modelContainer(for: FlightRecord.self)
    }
}

struct RootView: View {
    @Environment(AppState.self) private var state

    var body: some View {
        TabView {
            NavigationStack { MapTab() }
                .tabItem { Label("Map", systemImage: "map") }
            NavigationStack { TripsView() }
                .tabItem { Label("Trips", systemImage: "airplane") }
            NavigationStack { SettingsView() }
                .tabItem { Label("Programs", systemImage: "creditcard") }
        }
        .tint(Theme.accent)
        .sheet(isPresented: Binding(get: { !state.profile.hasOnboarded }, set: { _ in })) {
            OnboardingView()
                .interactiveDismissDisabled()
        }
    }
}

/// The Map tab opens the Wayfinder for your next flight.
struct MapTab: View {
    @Query(sort: \FlightRecord.scheduledDeparture) private var flights: [FlightRecord]

    var next: FlightRecord? { flights.first { $0.scheduledDeparture > Date.now.addingTimeInterval(-3 * 3600) } }

    var body: some View {
        if let next {
            WayfinderView(flight: next)
        } else {
            ContentUnavailableView("No upcoming flight", systemImage: "map",
                                   description: Text("Add a flight in Trips and its airport map shows up here."))
        }
    }
}
