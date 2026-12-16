import SwiftUI

/// Wayfinder v2 in the Terracotta palette (picked Dec 2026): warm sand, burnt orange, deep brown
/// ink. The live-location blue stays blue so "you are here" reads the same as in every map app.
enum Theme {
    static let page = Color(hex: 0xFBF6F1)        // screen background
    static let sand = Color(hex: 0xF3E6D8)        // map background
    static let inkDim = Color(hex: 0x7F6A5A)      // dimmest text
    static let liveText = Color(hex: 0x1F3F9E)    // "Live location" text
    static let qualify = Color(hex: 0xFADFD3)     // "you qualify" pill
    static let hero = Color(hex: 0x5A2416)        // hero card
    static let heroText = Color(hex: 0xF8D5C6)
    static let ink = Color(hex: 0x2A1A12)         // primary text
    static let inkSoft = Color(hex: 0x74533C)     // secondary text
    static let accent = Color(hex: 0xC2441F)      // burnt orange: route, pins, buttons
    static let accentDeep = Color(hex: 0x9A3112)  // orange text on light backgrounds
    static let selection = Color(hex: 0xFCEAE1)   // selected lounge row
    static let leaveBg = Color(hex: 0xFFEBC9)     // "Leave in 40m" chip
    static let leaveText = Color(hex: 0x7E4400)
    static let chip = Color(hex: 0xF4EEE8)        // neutral tag
    static let hairline = Color(hex: 0xEFE5DB)
    static let handle = Color(hex: 0xE2D3C5)
    static let dot = Color(hex: 0x2F5BD3)         // live blue dot
    static let warn = Color(hex: 0xB45309)
    static let priorityPass = Color(hex: 0x3D3A8C)

    /// The mockups use Space Grotesk for numbers and titles. Until the font is bundled, the system
    /// rounded design stands in.
    static func display(_ size: CGFloat, _ weight: Font.Weight = .bold) -> Font {
        .system(size: size, weight: weight, design: .rounded)
    }

    /// Badge for a lounge network: "AX" on orange for Amex lounges, "PP" on indigo for Priority Pass.
    static func badge(for networks: [String]) -> (text: String, color: Color) {
        if networks.contains(where: { $0.hasPrefix("centurion") || $0.hasPrefix("amex") }) { return ("AX", accent) }
        if networks.contains("priority_pass") { return ("PP", priorityPass) }
        if let n = networks.first { return (String(n.prefix(2)).uppercased(), ink) }
        return ("·", ink)
    }
}

extension Color {
    init(hex: UInt32) {
        self.init(red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }
}

struct LeaveChip: View {
    let text: String
    var body: some View {
        Text(text)
            .font(.system(size: 12, weight: .bold))
            .padding(.horizontal, 10).padding(.vertical, 6)
            .background(Theme.leaveBg, in: Capsule())
            .foregroundStyle(Theme.leaveText)
    }
}

struct TagChip: View {
    let text: String
    var strong = true
    var body: some View {
        Text(text)
            .font(.system(size: 11, weight: .bold))
            .padding(.horizontal, 6).padding(.vertical, 2)
            .background(strong ? Color.white : Theme.chip, in: RoundedRectangle(cornerRadius: 6))
            .foregroundStyle(strong ? Theme.accentDeep : Theme.inkSoft)
    }
}
