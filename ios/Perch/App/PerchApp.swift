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
            NavigationStack { TripsView() }
                .tabItem { Label("Trips", systemImage: "airplane.departure") }
            NavigationStack { SettingsView() }
                .tabItem { Label("Settings", systemImage: "gearshape") }
        }
        .sheet(isPresented: Binding(get: { !state.profile.hasOnboarded }, set: { _ in })) {
            OnboardingView()
                .interactiveDismissDisabled()
        }
    }
}
