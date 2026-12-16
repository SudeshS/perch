import SwiftUI
import SwiftData
import LoungeKit

/// Manual flight entry. Times are entered in the departure airport's local time, the way
/// they appear on the boarding pass, even if the phone is set to another time zone.
struct AddFlightView: View {
    @Environment(AppState.self) private var state
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    @State private var carrier = ""
    @State private var number = ""
    @State private var origin = ""
    @State private var destination = ""
    @State private var departure = Date.now.addingTimeInterval(3 * 3600)
    @State private var hasArrival = false
    @State private var arrival = Date.now.addingTimeInterval(6 * 3600)
    @State private var hasBoarding = false
    @State private var boarding = Date.now.addingTimeInterval(2.3 * 3600)
    @State private var terminal = ""
    @State private var gate = ""
    @State private var arrivalTerminal = ""
    @State private var arrivalGate = ""
    @State private var cabin: Cabin = .economy
    @State private var international = false

    var originTZ: TimeZone { state.data.airports[origin.uppercased()]?.tz ?? .current }
    var destTZ: TimeZone { state.data.airports[destination.uppercased()]?.tz ?? .current }

    var valid: Bool {
        carrier.count == 2 && !number.isEmpty && origin.count == 3 && destination.count == 3
    }

    var body: some View {
        Form {
            Section("Flight") {
                TextField("Airline code (e.g. UA, DL)", text: $carrier)
                    .textInputAutocapitalization(.characters).autocorrectionDisabled()
                    .onChange(of: carrier) { _, v in carrier = String(v.uppercased().prefix(2)) }
                TextField("Flight number", text: $number).keyboardType(.numberPad)
                TextField("From (airport code)", text: $origin)
                    .textInputAutocapitalization(.characters).autocorrectionDisabled()
                    .onChange(of: origin) { _, v in origin = String(v.uppercased().prefix(3)) }
                TextField("To (airport code)", text: $destination)
                    .textInputAutocapitalization(.characters).autocorrectionDisabled()
                    .onChange(of: destination) { _, v in destination = String(v.uppercased().prefix(3)) }
                if origin.count == 3 && state.data.airports[origin] == nil {
                    Text("\(origin) isn't mapped yet, so walking times won't be available there.")
                        .font(.caption).foregroundStyle(.orange)
                }
            }
            Section {
                DatePicker("Departs", selection: $departure)
                    .environment(\.timeZone, originTZ)
                Toggle("I know the boarding time", isOn: $hasBoarding)
                if hasBoarding {
                    DatePicker("Boarding", selection: $boarding).environment(\.timeZone, originTZ)
                }
                Toggle("Add arrival time", isOn: $hasArrival)
                if hasArrival {
                    DatePicker("Arrives", selection: $arrival).environment(\.timeZone, destTZ)
                }
            } header: { Text("Times") } footer: {
                Text("Enter local airport times. Without a boarding time, Perch assumes 40 minutes before departure (50 for international).")
            }
            Section("Gates (optional)") {
                TextField("Departure terminal", text: $terminal)
                TextField("Departure gate", text: $gate).textInputAutocapitalization(.characters)
                TextField("Arrival terminal", text: $arrivalTerminal)
                TextField("Arrival gate", text: $arrivalGate).textInputAutocapitalization(.characters)
            }
            Section {
                Picker("Cabin", selection: $cabin) {
                    ForEach(Cabin.allCases, id: \.self) { Text($0.displayName).tag($0) }
                }
                Toggle("International flight", isOn: $international)
            } header: { Text("Fare") } footer: {
                Text("Cabin matters: Basic Economy can't use the Sky Club, and some clubs need business class.")
            }
        }
        .navigationTitle("Add flight")
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            ToolbarItem(placement: .confirmationAction) { Button("Save", action: save).disabled(!valid) }
        }
    }

    func save() {
        let r = FlightRecord(marketingCarrier: carrier, flightNumber: number, origin: origin,
                             destination: destination, scheduledDeparture: departure, cabin: cabin)
        r.boardingTime = hasBoarding ? boarding : nil
        r.scheduledArrival = hasArrival ? arrival : nil
        r.departureTerminal = terminal.nilIfBlank
        r.departureGate = gate.nilIfBlank
        r.arrivalTerminal = arrivalTerminal.nilIfBlank
        r.arrivalGate = arrivalGate.nilIfBlank
        r.isInternational = international
        context.insert(r)
        try? context.save()
        dismiss()
    }
}

extension String {
    var nilIfBlank: String? {
        let t = trimmingCharacters(in: .whitespaces)
        return t.isEmpty ? nil : t
    }
}
