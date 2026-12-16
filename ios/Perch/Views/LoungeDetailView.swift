import SwiftUI
import SwiftData
import LoungeKit

struct LoungeDetailView: View {
    @Environment(AppState.self) private var state
    let plan: LoungePlan
    let airport: Airport
    let flight: FlightRecord
    @State private var reminderSet = false

    var body: some View {
        let tz = airport.tz
        List {
            Section("Where") {
                Text(plan.lounge.locationText)
                LabeledContent("Hours", value: Fmt.hours(plan.lounge.hours))
            }
            if let a = plan.lounge.amenities {
                Section {
                    AmenitiesView(amenities: a)
                } header: {
                    Text("What's offered")
                } footer: {
                    Text([a.note, "Confidence: \(a.confidence.rawValue.capitalized)"].compactMap { $0 }.joined(separator: " "))
                }
            }
            Section("Your time") {
                if let e = plan.enterAt { LabeledContent("Earliest entry", value: Fmt.time(e, tz: tz)) }
                if let l = plan.leaveBy { LabeledContent("Leave by", value: Fmt.time(l, tz: tz)) }
                LabeledContent("Time in lounge", value: Fmt.minutes(plan.usableMinutes))
                if let leave = plan.leaveBy, leave > .now {
                    Button(reminderSet ? "Reminder set" : "Remind me when it's time to leave") {
                        Task {
                            reminderSet = await LeaveReminder.schedule(loungeName: plan.lounge.name, leaveBy: leave,
                                                                       gate: flight.departureGate)
                        }
                    }
                    .disabled(reminderSet)
                }
            }
            if let route = plan.routeThere, !route.steps.isEmpty {
                Section("Directions to the lounge (\(Int(route.minutes.rounded())) min)") {
                    ForEach(Array(route.steps.enumerated()), id: \.offset) { i, s in
                        Text("\(i + 1). \(s.text)")
                    }
                }
            }
            if let route = plan.routeToGate, !route.steps.isEmpty {
                Section("Lounge to gate (\(Int(route.minutes.rounded())) min)") {
                    ForEach(Array(route.steps.enumerated()), id: \.offset) { i, s in
                        Text("\(i + 1). \(s.text)")
                    }
                }
            }
            if !plan.warnings.isEmpty {
                Section("Heads up") {
                    ForEach(plan.warnings, id: \.self) { Label($0, systemImage: "exclamationmark.triangle") }
                }
            }
            if let a = plan.access {
                Section("How you get in") {
                    Text(a.rule.label).font(.headline)
                    Text(a.summary)
                    if let g = a.rule.guests?.note { Text(g).font(.caption) }
                    if let n = a.rule.notes { Text(n).font(.caption) }
                    LabeledContent("Rule confidence", value: a.rule.confidence.rawValue.capitalized)
                    LabeledContent("Last checked", value: a.rule.lastVerified)
                }
            }
            Section("Sources") {
                LabeledContent("Lounge data confidence", value: plan.lounge.confidence.rawValue.capitalized)
                ForEach(plan.lounge.sources + (plan.access?.rule.sources ?? []), id: \.self) { s in
                    if let url = URL(string: s.url) { Link(s.title, destination: url) }
                }
            }
        }
        .navigationTitle(plan.lounge.name)
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct EditFlightView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Bindable var flight: FlightRecord

    var body: some View {
        Form {
            Section("Gate") {
                TextField("Departure terminal", text: binding(\.departureTerminal))
                TextField("Departure gate", text: binding(\.departureGate)).textInputAutocapitalization(.characters)
            }
            Section("Arrival") {
                TextField("Arrival terminal", text: binding(\.arrivalTerminal))
                TextField("Arrival gate", text: binding(\.arrivalGate)).textInputAutocapitalization(.characters)
            }
            Section("Fare") {
                Picker("Cabin", selection: Binding(get: { flight.cabin }, set: { flight.cabin = $0 })) {
                    ForEach(Cabin.allCases, id: \.self) { Text($0.displayName).tag($0) }
                }
                Toggle("International flight", isOn: $flight.isInternational)
            }
        }
        .navigationTitle("Edit \(flight.ident)")
        .toolbar { Button("Done") { try? context.save(); dismiss() } }
    }

    func binding(_ kp: ReferenceWritableKeyPath<FlightRecord, String?>) -> Binding<String> {
        Binding(get: { flight[keyPath: kp] ?? "" }, set: { flight[keyPath: kp] = $0.nilIfBlank })
    }
}

/// Amex-app style amenity grid: the food level first, then one tile per amenity.
struct AmenitiesView: View {
    let amenities: Amenities

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(amenities.food.displayName, systemImage: foodIcon)
                .font(.headline)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 140), alignment: .leading)], alignment: .leading, spacing: 10) {
                ForEach(amenities.items.filter { $0 != "Premium Food" }, id: \.self) { item in
                    Label(item, systemImage: Self.icon(for: item))
                        .font(.subheadline)
                }
            }
        }
        .padding(.vertical, 4)
    }

    private var foodIcon: String {
        switch amenities.food {
        case .premium, .meals: return "fork.knife"
        case .snacks: return "takeoutbag.and.cup.and.straw"
        case .none, .unknown: return "questionmark.circle"
        }
    }

    static func icon(for item: String) -> String {
        let s = item.lowercased()
        if s.contains("spirit") || s.contains("liquor") || s.contains("bar") { return "wineglass" }
        if s.contains("beer") || s.contains("wine") { return "mug" }
        if s.contains("shower") { return "shower" }
        if s.contains("wi-fi") || s.contains("wifi") { return "wifi" }
        if s.contains("tv") { return "tv" }
        if s.contains("monitor") { return "airplane.departure" }
        if s.contains("print") { return "printer" }
        if s.contains("suite") || s.contains("bed") { return "bed.double" }
        if s.contains("spa") { return "sparkles" }
        return "checkmark.circle"
    }
}
