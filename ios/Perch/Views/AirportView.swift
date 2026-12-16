import SwiftUI
import SwiftData
import LoungeKit

/// The main screen: every lounge you can use for this flight, Centurion first, with walking
/// time there, walking time to the gate and how long you can stay.
struct AirportView: View {
    @Environment(AppState.self) private var state
    @Query(sort: \FlightRecord.scheduledDeparture) private var allFlights: [FlightRecord]
    let flight: FlightRecord

    @State private var startChoice: StartChoice?
    @State private var showUnavailable = false
    @State private var editing = false

    enum StartChoice: Hashable {
        case node(String)
        case arrivalGate
    }

    var inbound: FlightRecord? { allFlights.inbound(to: flight) }
    var context: TripContext { inbound != nil ? .connecting : .departing }

    func defaultStart(_ airport: Airport) -> StartChoice {
        if inbound?.arrivalGate != nil { return .arrivalGate }
        return .node(airport.defaultNode(forTerminal: flight.departureTerminal)?.id ?? airport.checkpoints.first?.id ?? "")
    }

    func startPoint(_ airport: Airport) -> StartPoint {
        switch startChoice ?? defaultStart(airport) {
        case .node(let id): return .node(id)
        case .arrivalGate: return .gate(inbound?.arrivalGate ?? "", terminal: inbound?.arrivalTerminal)
        }
    }

    var body: some View {
        if let airport = state.data.airports[flight.origin] {
            TimelineView(.periodic(from: .now, by: 30)) { tl in
                if let plan = state.planner.plan(flight: flight.leg, context: context,
                                                 start: startPoint(airport), now: tl.date) {
                    content(plan, airport: airport, now: tl.date)
                }
            }
            .navigationTitle(airport.code)
            .toolbar { Button("Edit") { editing = true } }
            .sheet(isPresented: $editing) { NavigationStack { EditFlightView(flight: flight) } }
        } else {
            ContentUnavailableView("\(flight.origin) isn't mapped yet", systemImage: "map",
                                   description: Text("Perch has walking maps for SFO, JFK, LGA, EWR, ORD, DEN, SLC and LAX so far."))
        }
    }

    @ViewBuilder
    func content(_ plan: AirportPlan, airport: Airport, now: Date) -> some View {
        let tz = airport.tz
        List {
            Section {
                VStack(alignment: .leading, spacing: 6) {
                    Text("\(flight.ident) to \(flight.destination)").font(.headline)
                    HStack {
                        Label(flight.departureGate.map { "Gate \($0)" } ?? "Gate not known", systemImage: "door.left.hand.open")
                        Spacer()
                        Label("Boards \(Fmt.time(plan.boardingTime, tz: tz))\(plan.boardingIsEstimated ? " (est.)" : "")",
                              systemImage: "clock")
                    }
                    .font(.subheadline)
                    if let best = plan.options.first(where: { $0.status == .usable }), let leave = best.leaveBy {
                        Text("Leave \(best.lounge.name) by \(Fmt.time(leave, tz: tz))")
                            .font(.subheadline.weight(.semibold)).foregroundStyle(Color.accentColor)
                    }
                    if context == .connecting { Chip(text: "Connection: longer lounge windows apply", color: .blue) }
                }
            }
            Section("Starting from") {
                Picker("Start", selection: Binding(get: { startChoice ?? defaultStart(airport) }, set: { startChoice = $0 })) {
                    if let g = inbound?.arrivalGate { Text("Arrival gate \(g)").tag(StartChoice.arrivalGate) }
                    ForEach(airport.checkpoints) { c in Text(c.name).tag(StartChoice.node(c.id)) }
                    ForEach(airport.nodes.filter { $0.kind == .gates }) { n in Text(n.name).tag(StartChoice.node(n.id)) }
                }
                .pickerStyle(.menu)
            }
            Section {
                if plan.options.isEmpty {
                    Text("No lounges you can use on this flight.").foregroundStyle(.secondary)
                }
                ForEach(plan.options) { p in
                    NavigationLink { LoungeDetailView(plan: p, airport: airport, flight: flight) } label: {
                        LoungeCard(plan: p, tz: tz)
                    }
                }
            } header: { Text("Your lounges") } footer: {
                Text("Walking times are estimates (\(airport.walkingConfidence.rawValue) confidence) and include a \(state.profile.settings.bufferMinutes)-minute buffer before boarding.")
            }
            if !plan.unavailable.isEmpty {
                Section {
                    DisclosureGroup("Not available on this flight (\(plan.unavailable.count))", isExpanded: $showUnavailable) {
                        ForEach(plan.unavailable) { p in
                            VStack(alignment: .leading) {
                                Text(p.lounge.name)
                                Text(reason(p.status)).font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
        }
    }

    func reason(_ s: PlanStatus) -> String {
        switch s {
        case .notEligible(let r), .closed(let r): return r
        default: return ""
        }
    }
}

struct LoungeCard: View {
    let plan: LoungePlan
    let tz: TimeZone

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(plan.lounge.name).font(.headline)
                if plan.isPreferred { Image(systemName: "star.fill").foregroundStyle(.yellow).font(.caption) }
                Spacer()
                statusBadge
            }
            HStack(spacing: 14) {
                metric("figure.walk", plan.walkThereMinutes.map { "\($0) min there" } ?? "—")
                metric("door.left.hand.open", plan.walkToGateMinutes.map { "\($0) min to gate" } ?? "—")
            }
            .font(.caption)
            if let a = plan.access { Text(a.summary).font(.caption).foregroundStyle(.secondary) }
            ForEach(plan.warnings.prefix(2), id: \.self) { w in
                Label(w, systemImage: "exclamationmark.triangle").font(.caption2).foregroundStyle(.orange)
            }
        }
        .padding(.vertical, 4)
    }

    @ViewBuilder var statusBadge: some View {
        switch plan.status {
        case .usable:
            Text(Fmt.minutes(plan.usableMinutes)).font(.title3.weight(.bold)).foregroundStyle(.green)
        case .opensLater(let d):
            VStack(alignment: .trailing) {
                Text(Fmt.minutes(plan.usableMinutes)).font(.title3.weight(.bold))
                Text("from \(Fmt.time(d, tz: tz))").font(.caption2).foregroundStyle(.secondary)
            }
        case .noTime:
            Text("No time").font(.subheadline).foregroundStyle(.red)
        default:
            EmptyView()
        }
    }

    func metric(_ icon: String, _ text: String) -> some View {
        Label(text, systemImage: icon).foregroundStyle(.secondary)
    }
}
