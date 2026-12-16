import SwiftUI
import LoungeKit

/// Searchable list of cards, lounge memberships and statuses. Programs that come with another
/// (Priority Pass with Amex Platinum) show as included rather than as separate toggles.
struct ProgramPickerView: View {
    @Environment(AppState.self) private var state
    @State private var search = ""

    var body: some View {
        @Bindable var state = state
        let included = state.data.expand(state.profile.heldPrograms).subtracting(state.profile.heldPrograms)
        List {
            ForEach(ProgramCategory.allCases, id: \.self) { cat in
                let items = programs(in: cat)
                if !items.isEmpty {
                    Section(Self.title(cat)) {
                        ForEach(items) { p in
                            row(p, included: included.contains(p.id))
                        }
                    }
                }
            }
        }
        .searchable(text: $search, prompt: "Search cards, clubs, status")
        .navigationTitle("Your programs")
    }

    func programs(in cat: ProgramCategory) -> [Program] {
        state.data.programList.filter {
            $0.category == cat && (search.isEmpty || $0.name.localizedCaseInsensitiveContains(search) ||
                                   ($0.issuer ?? "").localizedCaseInsensitiveContains(search))
        }
    }

    @ViewBuilder
    func row(_ p: Program, included: Bool) -> some View {
        let held = state.profile.heldPrograms.contains(p.id)
        Button {
            if held { state.profile.heldPrograms.remove(p.id) } else { state.profile.heldPrograms.insert(p.id) }
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(p.name).foregroundStyle(.primary)
                    if let issuer = p.issuer { Text(issuer).font(.caption).foregroundStyle(.secondary) }
                    if included { Text("Included with another program").font(.caption).foregroundStyle(.green) }
                }
                Spacer()
                Image(systemName: held || included ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(held ? Color.accentColor : included ? .green : .secondary)
            }
        }
        .disabled(included && !held)
    }

    static func title(_ c: ProgramCategory) -> String {
        switch c {
        case .creditCard: return "Credit cards"
        case .loungeNetwork: return "Lounge memberships"
        case .airlineMembership: return "Airline club memberships"
        case .airlineStatus: return "Airline status"
        case .allianceStatus: return "Alliance status"
        }
    }
}

struct OnboardingView: View {
    @Environment(AppState.self) private var state

    var body: some View {
        @Bindable var state = state
        NavigationStack {
            VStack(spacing: 0) {
                Text("Pick the cards, memberships and status you hold. Perch uses them to work out which lounges you can get into.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .padding()
                ProgramPickerView()
            }
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { state.profile.hasOnboarded = true }
                        .disabled(state.profile.heldPrograms.isEmpty)
                }
            }
        }
    }
}
