import SwiftUI
import SwiftData
import LoungeKit

struct SettingsView: View {
    @Environment(AppState.self) private var state

    var body: some View {
        @Bindable var state = state
        Form {
            Section("Programs") {
                NavigationLink {
                    ProgramPickerView()
                } label: {
                    LabeledContent("Cards and memberships", value: "\(state.profile.heldPrograms.count) selected")
                }
            }
            Section {
                Stepper("Buffer before boarding: \(state.profile.settings.bufferMinutes) min",
                        value: $state.profile.settings.bufferMinutes, in: 0...30, step: 5)
                Stepper("Centurion first if at least \(state.profile.settings.minimumPreferredMinutes) min",
                        value: $state.profile.settings.minimumPreferredMinutes, in: 0...60, step: 5)
                Stepper("Boarding starts \(state.profile.settings.boardingLeadMinutes) min before departure",
                        value: $state.profile.settings.boardingLeadMinutes, in: 20...60, step: 5)
            } header: { Text("Timing") } footer: {
                Text("The boarding estimate is only used when a flight has no boarding time.")
            }
            Section("Flights from email") {
                NavigationLink("Set up Gmail forwarding") { EmailSetupView() }
            }
            Section {
                LabeledContent("Pins placed", value: "\(state.pins.pins.count)")
                ShareLink("Share pins", item: state.pins.exportJSON)
                LabeledContent("Map", value: MapProvider.current == .mapbox ? "Mapbox indoor" : "Apple Maps (no Mapbox token)")
            } header: { Text("Map pins") } footer: {
                Text("Pins you place on the airport map (Map → ••• → Place map pins) make the route line and live progress work. Share them to add them to Perch's built-in data.")
            }
            Section {
                Button("Show the setup screens again") { state.profile.hasOnboarded = false }
                    .tint(Theme.accent)
            }
            Section("About the data") {
                LabeledContent("Data version", value: state.data.dataVersion)
                LabeledContent("Airports mapped", value: state.data.airports.keys.sorted().joined(separator: ", "))
                Text("Lounge rules, hours and locations change often. Each lounge shows its sources and how confident Perch is. Perch is not affiliated with American Express, Priority Pass or any airline.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .navigationTitle("Programs & settings")
    }
}

/// Walks the user through the one-time Gmail filter that forwards airline mail to their Perch address.
struct EmailSetupView: View {
    @Environment(AppState.self) private var state
    @Environment(\.modelContext) private var context
    @State private var registering = false
    @State private var status: BackendClient.Status?
    @State private var error: String?
    @State private var lastSync: Int?

    static let gmailFilter =
        "from:(delta.com OR united.com OR aa.com OR alaskaair.com OR jetblue.com OR southwest.com) -category:promotions"

    var body: some View {
        @Bindable var state = state
        Form {
            Section {
                TextField("Name as on your tickets", text: $state.profile.legalName)
                    .textInputAutocapitalization(.characters)
            } header: { Text("1. Your name") } footer: {
                Text("Only bookings where you are a passenger are imported. Other people's trips are deleted, not stored.")
            }
            Section {
                TextField("https://…", text: $state.profile.backendURL)
                    .keyboardType(.URL).textInputAutocapitalization(.never).autocorrectionDisabled()
                if state.profile.importAddress.isEmpty {
                    Button(registering ? "Creating…" : "Create my import address", action: register)
                        .disabled(registering || state.profile.legalName.isEmpty || URL(string: state.profile.backendURL) == nil)
                } else {
                    LabeledContent("Forward to", value: state.profile.importAddress)
                    Button("Copy address") { UIPasteboard.general.string = state.profile.importAddress }
                }
            } header: { Text("2. Your import address") } footer: {
                Text("The import server URL comes from deploying the Perch backend (see the repo's backend folder).")
            }
            if !state.profile.importAddress.isEmpty {
                Section {
                    Text("In Gmail on the web: Settings → Forwarding and POP/IMAP → Add a forwarding address, and paste your import address.")
                    if let url = status?.forwardingConfirmationURL, let link = URL(string: url) {
                        Link("Confirm forwarding (link Gmail sent to Perch)", destination: link)
                    } else if let code = status?.forwardingConfirmationCode {
                        LabeledContent("Gmail confirmation code", value: code)
                    } else {
                        Text("Gmail will send a confirmation to Perch. Tap Check status after adding the address.")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    Button("Check status", action: checkStatus)
                } header: { Text("3. Let Gmail forward") }
                Section {
                    Text("Create a filter with this search, then choose Forward it to your Perch address:")
                    Text(Self.gmailFilter).font(.caption.monospaced()).textSelection(.enabled)
                    Button("Copy filter") { UIPasteboard.general.string = Self.gmailFilter }
                } header: { Text("4. Add the filter") } footer: {
                    Text("Gmail only forwards new mail. Forward existing confirmations by hand once, or add those flights manually.")
                }
                Section("Status") {
                    if let last = status?.lastEmailAt { LabeledContent("Last email", value: last.formatted()) }
                    if let skipped = status?.skippedNotPassenger, skipped > 0 {
                        LabeledContent("Skipped (not your flight)", value: "\(skipped)")
                    }
                    Button("Import flights now") {
                        Task { lastSync = await FlightImporter.sync(state: state, context: context) }
                    }
                    if let n = lastSync { Text("Added \(n) flight\(n == 1 ? "" : "s").").font(.caption) }
                }
            }
            if let error { Section { Text(error).foregroundStyle(.red).font(.caption) } }
        }
        .navigationTitle("Email import")
        .task { if !state.profile.importToken.isEmpty { checkStatus() } }
    }

    func register() {
        guard let base = URL(string: state.profile.backendURL) else { return }
        registering = true
        Task {
            defer { registering = false }
            do {
                let r = try await BackendClient.register(base: base, legalName: state.profile.legalName)
                state.profile.importToken = r.token
                state.profile.importAddress = r.importAddress
                error = nil
            } catch {
                self.error = error.localizedDescription
            }
        }
    }

    func checkStatus() {
        guard let client = BackendClient(profile: state.profile) else { return }
        Task {
            do { status = try await client.fetchStatus(); error = nil }
            catch { self.error = error.localizedDescription }
        }
    }
}
