import SwiftUI
import LoungeKit

/// Turn-by-turn walk to a lounge: map following the blue dot, a directions banner, minutes left.
struct WalkView: View {
    let plan: LoungePlan
    let airport: Airport
    let flight: FlightRecord
    @State private var tracker = WalkTracker()
    @State private var follow = true
    @Environment(AppState.self) private var state

    var route: Route? { plan.routeThere }

    var body: some View {
        ZStack(alignment: .top) {
            AirportMapView(center: airport.center ?? Coordinate(lat: 0, lon: 0),
                           pins: pins, route: route?.polyline,
                           snapped: snappedDot, follow: follow,
                           onIndoorFeatures: { state.setLiveFeatures($0, airport: airport.code) })
                .ignoresSafeArea()
            banner.padding(.horizontal, 12).padding(.top, 8)
        }
        .safeAreaInset(edge: .bottom) { footer }
        .navigationTitle(plan.lounge.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            Button { follow.toggle() } label: {
                Image(systemName: follow ? "location.fill" : "location")
            }
        }
        .onAppear { tracker.start(route: route) }
        .onDisappear { tracker.stop() }
    }

    var pins: [MapPin] {
        guard let n = airport.nodes.first(where: { $0.id == plan.lounge.node }), let c = n.coordinate else { return [] }
        return [MapPin(id: plan.lounge.id, title: plan.lounge.name, coordinate: c.cl, kind: .lounge, highlighted: true)]
    }

    /// Show the snapped dot only when it adds something: GPS is poor or the steps are driving it.
    var snappedDot: Coordinate? {
        guard let p = tracker.progress else { return nil }
        if let f = tracker.fix, f.horizontalAccuracy <= 15 { return nil }
        return p.snapped
    }

    var banner: some View {
        let step = tracker.currentStep ?? route?.steps.first
        return VStack(alignment: .leading, spacing: 4) {
            if let step {
                Text(step.note ?? stepTitle(step)).font(Theme.display(19)).foregroundStyle(.white)
                if step.note != nil { Text(stepTitle(step)).font(.subheadline).foregroundStyle(.white.opacity(0.85)) }
            } else {
                Text("You're there").font(Theme.display(19)).foregroundStyle(.white)
            }
            if route?.polyline == nil {
                Text("Map pins for this route aren't placed yet, so the dot shows where you are but the minutes left are the estimate.")
                    .font(.caption).foregroundStyle(.white.opacity(0.8))
            } else if tracker.progress?.isOffRoute == true {
                Text("You look off the route, or GPS is weak here.").font(.caption).foregroundStyle(.white.opacity(0.9))
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.accent, in: RoundedRectangle(cornerRadius: 16))
        .shadow(radius: 6)
    }

    func stepTitle(_ s: RouteStep) -> String {
        switch s.kind {
        case .walk: return "Walk to \(s.to.name)"
        case .train: return "Take the train to \(s.to.name)"
        case .landside: return "Exit security, then go to \(s.to.name)"
        }
    }

    var footer: some View {
        let left = tracker.minutesLeft ?? route?.minutes ?? 0
        return HStack {
            VStack(alignment: .leading) {
                Text("\(Int(left.rounded())) min").font(Theme.display(26)).foregroundStyle(Theme.ink)
                Text("to \(plan.lounge.name)").font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            if let leave = plan.leaveBy {
                VStack(alignment: .trailing) {
                    Text("Leave lounge by").font(.caption).foregroundStyle(.secondary)
                    Text(Fmt.time(leave, tz: airport.tz)).font(Theme.display(20)).foregroundStyle(Theme.accent)
                }
            }
        }
        .padding(16)
        .background(.white)
        .overlay(alignment: .top) {
            if let p = tracker.progress {
                GeometryReader { g in
                    Rectangle().fill(Theme.accent).frame(width: g.size.width * p.fraction, height: 3)
                }.frame(height: 3)
            }
        }
    }
}
