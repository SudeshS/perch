import SwiftUI
import SwiftData
import LoungeKit

struct TripsView: View {
    @Environment(AppState.self) private var state
    @Environment(\.modelContext) private var context
    @Query(sort: \FlightRecord.scheduledDeparture) private var flights: [FlightRecord]
    @State private var showingAdd = false
    @State private var syncing = false

    var upcoming: [FlightRecord] { flights.filter { $0.scheduledDeparture > Date.now.addingTimeInterval(-3 * 3600) } }
    var past: [FlightRecord] { flights.filter { $0.scheduledDeparture <= Date.now.addingTimeInterval(-3 * 3600) } }

    var body: some View {
        List {
            if upcoming.isEmpty {
                ContentUnavailableView("No upcoming flights", systemImage: "airplane",
                                       description: Text("Add a flight, or set up email import in Settings."))
            }
            Section("Upcoming") {
                ForEach(upcoming) { f in
                    NavigationLink { WayfinderView(flight: f) } label: { FlightRow(flight: f, connecting: flights.inbound(to: f) != nil) }
                }
                .onDelete { delete(upcoming, $0) }
            }
            if !past.isEmpty {
                Section("Past") {
                    ForEach(past.reversed()) { f in FlightRow(flight: f, connecting: false) }
                        .onDelete { delete(past.reversed(), $0) }
                }
            }
            if let err = state.lastImportError {
                Section { Label(err, systemImage: "exclamationmark.triangle").font(.caption) }
            }
        }
        .navigationTitle("Trips")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button { showingAdd = true } label: { Image(systemName: "plus") }
            }
        }
        .sheet(isPresented: $showingAdd) { NavigationStack { AddFlightView() } }
        .refreshable { await FlightImporter.sync(state: state, context: context) }
        .task { await FlightImporter.sync(state: state, context: context) }
    }

    func delete(_ list: [FlightRecord], _ offsets: IndexSet) {
        for i in offsets { context.delete(list[i]) }
        try? context.save()
    }
}

struct FlightRow: View {
    @Environment(AppState.self) private var state
    let flight: FlightRecord
    let connecting: Bool

    var body: some View {
        let tz = state.data.airports[flight.origin]?.tz ?? .current
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text("\(flight.origin) → \(flight.destination)").font(.headline)
                Spacer()
                Text(flight.ident).font(.subheadline.monospaced()).foregroundStyle(.secondary)
            }
            Text(Fmt.dayTime(flight.scheduledDeparture, tz: tz)).font(.subheadline)
            HStack(spacing: 8) {
                if let g = flight.departureGate { Chip(text: "Gate \(g)") }
                if connecting { Chip(text: "Connection") }
                if flight.source == .email { Chip(text: "From email") }
                if state.data.airports[flight.origin] == nil { Chip(text: "Airport not mapped yet") }
            }
        }
        .padding(.vertical, 2)
    }
}

struct Chip: View {
    let text: String
    var color: Color = .secondary
    var body: some View {
        Text(text)
            .font(.caption2.weight(.medium))
            .padding(.horizontal, 6).padding(.vertical, 2)
            .background(color.opacity(0.15), in: Capsule())
            .foregroundStyle(color)
    }
}
