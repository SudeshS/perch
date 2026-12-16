import SwiftUI
import SwiftData
import LoungeKit

/// Map-first lounge planner (the "Wayfinder" design): the real airport map on top with the live
/// blue dot, and a bottom sheet listing every lounge you can use, best first.
struct WayfinderView: View {
    @Environment(AppState.self) private var state
    @Query(sort: \FlightRecord.scheduledDeparture) private var allFlights: [FlightRecord]
    let flight: FlightRecord

    @State private var startChoice: AirportView.StartChoice?
    @State private var selected: String?
    @State private var walking: LoungePlan?
    @State private var sheetExpanded = true
    @State private var placingPins = false
    @State private var pinTarget: String?
    @State private var showList = false
    @State private var editing = false

    var inbound: FlightRecord? { allFlights.inbound(to: flight) }
    var context: TripContext { inbound != nil ? .connecting : .departing }

    func defaultStart(_ airport: Airport) -> AirportView.StartChoice {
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
                if let plan = state.planner.plan(flight: flight.leg, context: context, start: startPoint(airport), now: tl.date) {
                    screen(plan, airport: airport)
                }
            }
            .navigationTitle(airport.code)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                Menu {
                    Button("List view", systemImage: "list.bullet") { showList = true }
                    Button("Edit flight", systemImage: "pencil") { editing = true }
                    Button(placingPins ? "Done placing pins" : "Place map pins", systemImage: "mappin.and.ellipse") {
                        placingPins.toggle()
                    }
                } label: { Image(systemName: "ellipsis.circle") }
            }
            .sheet(isPresented: $editing) { NavigationStack { EditFlightView(flight: flight) } }
            .navigationDestination(isPresented: $showList) { AirportView(flight: flight) }
            .navigationDestination(item: $walking) { p in WalkView(plan: p, airport: airport, flight: flight) }
            .task { OfflineAirports.shared.prefetch(airport) }
        } else {
            ContentUnavailableView("\(flight.origin) isn't mapped yet", systemImage: "map",
                                   description: Text("Perch has walking maps for SFO, JFK, LGA, EWR, ORD, DEN, SLC and LAX so far."))
        }
    }

    func placePin(_ c: Coordinate, airport: Airport) {
        guard let id = pinTarget else { return }
        state.pins.set(airport.code, id, c, level: nil)
    }

    func pins(_ plan: AirportPlan, airport: Airport) -> [MapPin] {
        var out: [MapPin] = []
        for p in plan.options {
            if let n = airport.nodes.first(where: { $0.id == p.lounge.node }), let c = n.coordinate {
                out.append(MapPin(id: p.lounge.id, title: p.lounge.name, coordinate: c.cl, kind: .lounge,
                                  highlighted: p.lounge.id == (selected ?? plan.options.first?.lounge.id)))
            }
        }
        // The exact gate when a map lists it, otherwise the middle of its gate area.
        if let exact = state.gateFeature(flight.departureGate, airport: airport.code) {
            out.append(MapPin(id: "gate", title: "Gate \(exact.name)", coordinate: exact.coordinate.cl, kind: .gate))
        } else if let g = airport.node(forGate: flight.departureGate, terminal: flight.departureTerminal), let c = g.coordinate {
            out.append(MapPin(id: "gate", title: flight.departureGate.map { "Gate \($0)" } ?? g.name, coordinate: c.cl, kind: .gate))
        }
        return out
    }

    @ViewBuilder
    func screen(_ plan: AirportPlan, airport: Airport) -> some View {
        let focus = plan.options.first { $0.lounge.id == selected } ?? plan.options.first
        let center = airport.center ?? Coordinate(lat: 0, lon: 0)
        let longPress: ((Coordinate) -> Void)? = placingPins ? { c in placePin(c, airport: airport) } : nil
        ZStack(alignment: .bottom) {
            AirportMapView(center: center, pins: pins(plan, airport: airport), route: focus?.routeThere?.polyline,
                           snapped: nil, onLongPress: longPress,
                           onIndoorFeatures: { state.setLiveFeatures($0, airport: airport.code) })
                .ignoresSafeArea(edges: .bottom)
            if placingPins {
                PinPlacer(airport: airport, target: $pinTarget)
                    .padding()
            } else {
                LoungeSheet(plan: plan, airport: airport, flight: flight, context: context,
                            selected: $selected, expanded: $sheetExpanded,
                            startChoice: Binding(get: { startChoice ?? defaultStart(airport) }, set: { startChoice = $0 }),
                            inbound: inbound, onWalk: { walking = $0 })
            }
        }
        .background(Theme.sand)
    }
}

/// The white bottom sheet with the lounge rows ("34m to relax").
struct LoungeSheet: View {
    let plan: AirportPlan
    let airport: Airport
    let flight: FlightRecord
    let context: TripContext
    @Binding var selected: String?
    @Binding var expanded: Bool
    @Binding var startChoice: AirportView.StartChoice
    let inbound: FlightRecord?
    let onWalk: (LoungePlan) -> Void

    var body: some View {
        let tz = airport.tz
        VStack(alignment: .leading, spacing: 10) {
            Capsule().fill(Theme.handle).frame(width: 40, height: 5).frame(maxWidth: .infinity)
                .padding(.top, 8)
                .onTapGesture { withAnimation(.snappy) { expanded.toggle() } }
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(flight.ident) to \(flight.destination)").font(Theme.display(24)).foregroundStyle(Theme.ink)
                    Text("\(flight.departureGate.map { "Gate \($0)" } ?? "Gate not known") · boards \(Fmt.time(plan.boardingTime, tz: tz))\(plan.boardingIsEstimated ? " (est.)" : "")")
                        .font(.subheadline).foregroundStyle(Theme.inkSoft)
                }
                Spacer()
                if let best = plan.options.first(where: { $0.status == .usable }), let leave = best.leaveBy {
                    LeaveChip(text: "Leave \(Fmt.relative(leave))")
                }
            }
            if expanded {
                Picker("From", selection: $startChoice) {
                    if let g = inbound?.arrivalGate { Text("From arrival gate \(g)").tag(AirportView.StartChoice.arrivalGate) }
                    ForEach(airport.checkpoints) { c in Text("From \(c.name)").tag(AirportView.StartChoice.node(c.id)) }
                    ForEach(airport.nodes.filter { $0.kind == .gates }) { n in Text("From \(n.name)").tag(AirportView.StartChoice.node(n.id)) }
                }
                .pickerStyle(.menu).tint(Theme.accent)
                ScrollView {
                    VStack(spacing: 8) {
                        if plan.options.isEmpty {
                            Text("No lounges you can use on this flight.").foregroundStyle(.secondary).padding()
                        }
                        ForEach(plan.options) { p in
                            WayfinderRow(plan: p, tz: tz, isSelected: p.lounge.id == (selected ?? plan.options.first?.lounge.id),
                                         airport: airport, flight: flight, onWalk: { onWalk(p) })
                                .onTapGesture { selected = p.lounge.id }
                        }
                        if !plan.unavailable.isEmpty {
                            Text("\(plan.unavailable.count) more lounges here aren't available on this flight. See List view for why.")
                                .font(.caption).foregroundStyle(.secondary).padding(.top, 4)
                        }
                    }
                }
                .frame(maxHeight: 360)
            }
        }
        .padding(.horizontal, 16).padding(.bottom, 12)
        .background(.white, in: UnevenRoundedRectangle(topLeadingRadius: 26, topTrailingRadius: 26))
        .shadow(color: .black.opacity(0.12), radius: 12, y: -2)
    }
}

struct WayfinderRow: View {
    let plan: LoungePlan
    let tz: TimeZone
    let isSelected: Bool
    let airport: Airport
    let flight: FlightRecord
    let onWalk: () -> Void

    var tags: [String] {
        var t: [String] = []
        if let a = plan.lounge.amenities {
            if a.food != .unknown { t.append(a.food.shortName) }
            if a.items.contains(where: { $0.lowercased().contains("spirit") || $0.lowercased().contains("bar") }) { t.append("Bar") }
            if a.items.contains(where: { $0.lowercased().contains("shower") }) { t.append("Showers") }
        }
        return t
    }

    var subtitle: String {
        var parts: [String] = []
        if let w = plan.walkThereMinutes { parts.append("\(w) min") }
        parts.append(plan.lounge.locationText)
        return parts.joined(separator: " · ")
    }

    var body: some View {
        let badge = Theme.badge(for: plan.lounge.networks)
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center, spacing: 12) {
                Text(badge.text)
                    .font(Theme.display(14))
                    .foregroundStyle(.white)
                    .frame(width: 44, height: 44)
                    .background(badge.color, in: RoundedRectangle(cornerRadius: 12))
                VStack(alignment: .leading, spacing: 3) {
                    Text(plan.lounge.name).font(.system(size: 16, weight: .bold)).foregroundStyle(Theme.ink)
                    Text(subtitle).font(.system(size: 13)).foregroundStyle(Theme.inkSoft).lineLimit(1)
                    if !tags.isEmpty {
                        HStack(spacing: 4) { ForEach(tags, id: \.self) { TagChip(text: $0, strong: isSelected) } }
                    }
                }
                Spacer(minLength: 4)
                VStack(alignment: .trailing, spacing: 0) {
                    switch plan.status {
                    case .usable, .opensLater:
                        Text("\(plan.usableMinutes)m").font(Theme.display(22)).foregroundStyle(Theme.accentDeep)
                        Text("to relax").font(.system(size: 11)).foregroundStyle(Theme.inkSoft)
                        if case .opensLater(let d) = plan.status {
                            Text("from \(Fmt.time(d, tz: tz))").font(.system(size: 11)).foregroundStyle(Theme.inkSoft)
                        }
                    case .noTime:
                        Text("—").font(Theme.display(22)).foregroundStyle(Theme.ink)
                        Text("no time").font(.system(size: 11)).foregroundStyle(Theme.inkSoft)
                    default:
                        EmptyView()
                    }
                }
            }
            if isSelected {
                ForEach(plan.warnings.prefix(1), id: \.self) { w in
                    Text(w).font(.caption).foregroundStyle(Theme.leaveText)
                        .padding(.horizontal, 8).padding(.vertical, 4)
                        .background(Theme.leaveBg, in: RoundedRectangle(cornerRadius: 8))
                }
                HStack {
                    Button("Walk there", systemImage: "location.north.fill", action: onWalk)
                        .buttonStyle(.borderedProminent).tint(Theme.accent).controlSize(.small)
                    NavigationLink("Details") { LoungeDetailView(plan: plan, airport: airport, flight: flight) }
                        .buttonStyle(.bordered).controlSize(.small).tint(Theme.ink)
                }
            }
        }
        .padding(12)
        .background(isSelected ? Theme.selection : .clear, in: RoundedRectangle(cornerRadius: 16))
        .contentShape(Rectangle())
    }
}

extension Amenities.FoodLevel {
    var shortName: String {
        switch self {
        case .premium: return "Premium food"
        case .meals: return "Meals"
        case .snacks: return "Snacks"
        case .none: return "No food"
        case .unknown: return "Food ?"
        }
    }
}
