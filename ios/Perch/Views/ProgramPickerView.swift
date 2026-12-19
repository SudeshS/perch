import SwiftUI
import LoungeKit

/// Cards, lounge memberships and statuses, in the Wayfinder Terracotta look. Programs that come
/// with another (Priority Pass with Amex Platinum) show as included rather than as separate toggles.
/// Used in onboarding and from the Programs tab.
struct ProgramPickerView: View {
    @Environment(AppState.self) private var state
    @State private var search = ""
    @State private var category: ProgramCategory?

    var body: some View {
        let included = state.data.expand(state.profile.heldPrograms).subtracting(state.profile.heldPrograms)
        VStack(spacing: 12) {
            SearchField(text: $search)
            CategoryChips(selected: $category)
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 18, pinnedViews: []) {
                    ForEach(ProgramCategory.allCases, id: \.self) { cat in
                        let items = programs(in: cat)
                        if !items.isEmpty && (category == nil || category == cat) {
                            VStack(alignment: .leading, spacing: 8) {
                                Text(Self.title(cat).uppercased())
                                    .font(.system(size: 12, weight: .bold))
                                    .tracking(0.6)
                                    .foregroundStyle(Theme.inkSoft)
                                    .padding(.leading, 4)
                                VStack(spacing: 0) {
                                    ForEach(Array(items.enumerated()), id: \.element.id) { i, p in
                                        ProgramRow(program: p,
                                                   held: state.profile.heldPrograms.contains(p.id),
                                                   includedBy: included.contains(p.id) ? includer(of: p.id) : nil) {
                                            toggle(p.id)
                                        }
                                        if i < items.count - 1 { Divider().overlay(Theme.hairline).padding(.leading, 68) }
                                    }
                                }
                                .background(.white, in: RoundedRectangle(cornerRadius: 18))
                            }
                        }
                    }
                    if ProgramCategory.allCases.allSatisfy({ programs(in: $0).isEmpty }) {
                        Text("Nothing matches \u{201C}\(search)\u{201D}.")
                            .font(.subheadline).foregroundStyle(Theme.inkSoft)
                            .frame(maxWidth: .infinity).padding(.top, 40)
                    }
                }
                .padding(.bottom, 24)
            }
            .scrollDismissesKeyboard(.immediately)
        }
        .padding(.horizontal, 16)
        .background(Theme.page)
        .navigationTitle("Your programs")
    }

    func toggle(_ id: String) {
        if state.profile.heldPrograms.contains(id) { state.profile.heldPrograms.remove(id) }
        else { state.profile.heldPrograms.insert(id) }
    }

    /// Name of the held program that brings this one along ("The Platinum Card").
    func includer(of id: String) -> String {
        let holder = state.profile.heldPrograms.first { state.data.expand([$0]).contains(id) }
        return holder.flatMap { h in state.data.programList.first { $0.id == h }?.name } ?? "another program"
    }

    func programs(in cat: ProgramCategory) -> [Program] {
        state.data.programList.filter {
            $0.category == cat && (search.isEmpty || $0.name.localizedCaseInsensitiveContains(search) ||
                                   ($0.issuer ?? "").localizedCaseInsensitiveContains(search))
        }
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

    static func shortTitle(_ c: ProgramCategory) -> String {
        switch c {
        case .creditCard: return "Cards"
        case .loungeNetwork: return "Lounge passes"
        case .airlineMembership: return "Airline clubs"
        case .airlineStatus: return "Airline status"
        case .allianceStatus: return "Alliances"
        }
    }
}

struct ProgramRow: View {
    let program: Program
    let held: Bool
    /// Set when another held program includes this one.
    let includedBy: String?
    let onTap: () -> Void

    var badge: (text: String, color: Color) {
        let source = program.issuer ?? program.name
        let letters = source.split(separator: " ").compactMap(\.first).prefix(2)
        let text = String(letters).uppercased()
        switch program.category {
        case .creditCard: return (text, Theme.accent)
        case .loungeNetwork: return (text, Theme.priorityPass)
        case .airlineMembership, .airlineStatus: return (program.airline ?? text, Theme.ink)
        case .allianceStatus: return (text, Theme.inkSoft)
        }
    }

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 12) {
                Text(badge.text)
                    .font(Theme.display(14))
                    .foregroundStyle(.white)
                    .frame(width: 44, height: 44)
                    .background(badge.color, in: RoundedRectangle(cornerRadius: 12))
                VStack(alignment: .leading, spacing: 3) {
                    Text(program.name).font(.system(size: 16, weight: .semibold)).foregroundStyle(Theme.ink)
                        .multilineTextAlignment(.leading)
                    if let issuer = program.issuer, issuer != program.name {
                        Text(issuer).font(.system(size: 13)).foregroundStyle(Theme.inkSoft)
                    }
                    if let includedBy {
                        Text("Included with \(includedBy)")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(Theme.accentDeep)
                            .padding(.horizontal, 6).padding(.vertical, 2)
                            .background(Theme.qualify, in: RoundedRectangle(cornerRadius: 6))
                    }
                }
                Spacer(minLength: 8)
                Image(systemName: held || includedBy != nil ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 22))
                    .foregroundStyle(held ? Theme.accent : includedBy != nil ? Theme.accentDeep.opacity(0.45) : Theme.handle)
            }
            .padding(.horizontal, 12).padding(.vertical, 10)
            .background(held ? Theme.selection : .clear)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(includedBy != nil && !held)
        .accessibilityAddTraits(held ? .isSelected : [])
    }
}

private struct SearchField: View {
    @Binding var text: String
    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass").foregroundStyle(Theme.inkSoft)
            TextField("Search cards, clubs, status", text: $text)
                .foregroundStyle(Theme.ink)
                .autocorrectionDisabled()
            if !text.isEmpty {
                Button { text = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(Theme.handle) }
                    .accessibilityLabel("Clear search")
            }
        }
        .padding(.horizontal, 14).padding(.vertical, 11)
        .background(.white, in: Capsule())
        .overlay(Capsule().stroke(Theme.hairline))
    }
}

private struct CategoryChips: View {
    @Binding var selected: ProgramCategory?
    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                chip("All", isOn: selected == nil) { selected = nil }
                ForEach(ProgramCategory.allCases, id: \.self) { c in
                    chip(ProgramPickerView.shortTitle(c), isOn: selected == c) { selected = selected == c ? nil : c }
                }
            }
        }
    }

    func chip(_ title: String, isOn: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 13, weight: .semibold))
                .padding(.horizontal, 12).padding(.vertical, 7)
                .background(isOn ? Theme.ink : .white, in: Capsule())
                .foregroundStyle(isOn ? .white : Theme.inkSoft)
                .overlay(Capsule().stroke(isOn ? .clear : Theme.hairline))
        }
        .buttonStyle(.plain)
    }
}

/// First-run flow: a welcome card, then the program picker, then a short summary.
struct OnboardingView: View {
    @Environment(AppState.self) private var state
    @State private var step = 0

    var body: some View {
        ZStack {
            Theme.page.ignoresSafeArea()
            switch step {
            case 0: welcome
            case 1: picker
            default: summary
            }
        }
        .animation(.snappy, value: step)
    }

    // MARK: Step 1

    var welcome: some View {
        VStack(alignment: .leading, spacing: 0) {
            Spacer()
            VStack(alignment: .leading, spacing: 14) {
                Image(systemName: "sofa.fill")
                    .font(.system(size: 26, weight: .bold))
                    .foregroundStyle(Theme.hero)
                    .frame(width: 56, height: 56)
                    .background(Theme.heroText, in: RoundedRectangle(cornerRadius: 16))
                Text("Perch").font(Theme.display(40)).foregroundStyle(.white)
                Text("Every lounge you can get into, how long you can stay, and exactly when to head to your gate.")
                    .font(.system(size: 17)).foregroundStyle(Theme.heroText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(24)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.hero, in: RoundedRectangle(cornerRadius: 28))

            VStack(alignment: .leading, spacing: 14) {
                feature("map.fill", "Live airport map", "Your blue dot, lounges and gate on the real indoor map.")
                feature("clock.fill", "Time to relax", "Minutes you'll get in each lounge, with a leave-by time.")
                feature("checkmark.seal.fill", "Rules checked for you", "Guest policies, time windows and closures, per flight.")
            }
            .padding(.top, 24).padding(.horizontal, 4)
            Spacer()
            PrimaryButton(title: "Get started") { step = 1 }
        }
        .padding(20)
    }

    func feature(_ icon: String, _ title: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Theme.accent)
                .frame(width: 34, height: 34)
                .background(Theme.selection, in: RoundedRectangle(cornerRadius: 10))
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 15, weight: .semibold)).foregroundStyle(Theme.ink)
                Text(text).font(.system(size: 14)).foregroundStyle(Theme.inkSoft)
            }
        }
    }

    // MARK: Step 2

    var picker: some View {
        VStack(alignment: .leading, spacing: 0) {
            StepHeader(step: 1, of: 2, onBack: { step = 0 })
            Text("What do you carry?").font(Theme.display(28)).foregroundStyle(Theme.ink)
                .padding(.horizontal, 20).padding(.top, 8)
            Text("Pick your cards, memberships and status. Perch uses them to work out which lounges you can get into.")
                .font(.system(size: 15)).foregroundStyle(Theme.inkSoft)
                .padding(.horizontal, 20).padding(.top, 6).padding(.bottom, 14)
            ProgramPickerView()
            let n = state.profile.heldPrograms.count
            PrimaryButton(title: n == 0 ? "Pick at least one" : "Continue · \(n) selected", enabled: n > 0) { step = 2 }
                .padding(.horizontal, 20).padding(.vertical, 12)
                .background(Theme.page)
        }
    }

    // MARK: Step 3

    var summary: some View {
        let held = state.profile.heldPrograms
        let all = state.data.expand(held)
        let lounges = state.data.lounges.filter { l in
            state.data.rules.contains { r in l.networks.contains(r.network) && r.grantedBy.contains { all.contains($0) } }
        }
        let airports = Set(lounges.map(\.airport)).count
        return VStack(alignment: .leading, spacing: 0) {
            StepHeader(step: 2, of: 2, onBack: { step = 1 })
            Spacer()
            VStack(alignment: .leading, spacing: 10) {
                Text("You're set").font(Theme.display(32)).foregroundStyle(Theme.ink)
                Text("With what you carry, Perch found:").font(.system(size: 16)).foregroundStyle(Theme.inkSoft)
                HStack(spacing: 12) {
                    stat("\(lounges.count)", "lounges you can use")
                    stat("\(airports)", "airports mapped")
                }
                .padding(.top, 6)
                if !all.subtracting(held).isEmpty {
                    let extras = state.data.programList.filter { all.subtracting(held).contains($0.id) }.map(\.name)
                    Text("Includes \(extras.joined(separator: ", ")).")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Theme.accentDeep)
                        .padding(.horizontal, 10).padding(.vertical, 6)
                        .background(Theme.qualify, in: RoundedRectangle(cornerRadius: 10))
                }
                Text("Add a flight in Trips, or forward airline emails, and its airport map opens on the Map tab.")
                    .font(.system(size: 14)).foregroundStyle(Theme.inkSoft).padding(.top, 8)
            }
            .padding(.horizontal, 20)
            Spacer()
            PrimaryButton(title: "Open Perch") { state.profile.hasOnboarded = true }
                .padding(20)
        }
    }

    func stat(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value).font(Theme.display(34)).foregroundStyle(Theme.accentDeep)
            Text(label).font(.system(size: 13)).foregroundStyle(Theme.inkSoft)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.white, in: RoundedRectangle(cornerRadius: 18))
    }
}

private struct StepHeader: View {
    let step: Int
    let of: Int
    let onBack: () -> Void
    var body: some View {
        HStack {
            Button(action: onBack) {
                Image(systemName: "chevron.left")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Theme.ink)
                    .frame(width: 40, height: 40)
                    .background(.white, in: Circle())
            }
            .accessibilityLabel("Back")
            Spacer()
            HStack(spacing: 6) {
                ForEach(1...of, id: \.self) { i in
                    Capsule().fill(i <= step ? Theme.accent : Theme.handle).frame(width: i == step ? 22 : 8, height: 8)
                }
            }
            Spacer()
            Color.clear.frame(width: 40, height: 40)
        }
        .padding(.horizontal, 20).padding(.top, 8)
    }
}

struct PrimaryButton: View {
    let title: String
    var enabled = true
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 17, weight: .semibold))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
                .background(enabled ? Theme.accent : Theme.handle, in: RoundedRectangle(cornerRadius: 16))
                .foregroundStyle(enabled ? .white : Theme.inkSoft)
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
    }
}
