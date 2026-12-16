import SwiftUI
import LoungeKit

/// Lets you place walking-graph nodes on the real indoor map: pick a place, then long-press its
/// spot on the map. Used to give lounges, checkpoints and gate areas accurate positions.
struct PinPlacer: View {
    @Environment(AppState.self) private var state
    let airport: Airport
    @Binding var target: String?

    var placeable: [AirportNode] { airport.nodes.filter { $0.kind != .train } }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Place map pins").font(Theme.display(17))
            Text("Choose a place, then long-press where it is on the map. Switch floors with the floor picker first.")
                .font(.caption).foregroundStyle(.secondary)
            Picker("Place", selection: $target) {
                Text("Choose…").tag(String?.none)
                ForEach(placeable) { n in
                    Text("\(n.coordinate == nil ? "○" : "●") \(n.name)").tag(Optional(n.id))
                }
            }
            .pickerStyle(.menu).tint(Theme.accent)
            let done = placeable.filter { $0.coordinate != nil }.count
            Text("\(done) of \(placeable.count) placed at \(airport.code)").font(.caption2).foregroundStyle(.secondary)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.white, in: RoundedRectangle(cornerRadius: 18))
        .shadow(color: .black.opacity(0.12), radius: 10)
    }
}
