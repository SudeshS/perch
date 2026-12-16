import Foundation
import UserNotifications
import LoungeKit

enum Fmt {
    /// "5:20 PM" in the airport's local time, which is what boarding passes and signs show.
    static func time(_ date: Date, tz: TimeZone) -> String {
        let f = DateFormatter()
        f.timeZone = tz
        f.dateStyle = .none
        f.timeStyle = .short
        return f.string(from: date)
    }

    static func dayTime(_ date: Date, tz: TimeZone) -> String {
        let f = DateFormatter()
        f.timeZone = tz
        f.setLocalizedDateFormatFromTemplate("EEE MMM d, h:mm a")
        return f.string(from: date)
    }

    /// "in 40m", "in 1h 5m", or "now".
    static func relative(_ date: Date, from now: Date = .now) -> String {
        let m = Int((date.timeIntervalSince(now) / 60).rounded(.down))
        if m <= 0 { return "now" }
        if m < 60 { return "in \(m)m" }
        return m % 60 == 0 ? "in \(m / 60)h" : "in \(m / 60)h \(m % 60)m"
    }

    static func minutes(_ m: Int) -> String {
        if m < 60 { return "\(m) min" }
        let h = m / 60, r = m % 60
        return r == 0 ? "\(h) h" : "\(h) h \(r) min"
    }

    static func hours(_ hours: [HoursRange]?) -> String {
        guard let hours, !hours.isEmpty else { return "Hours not known" }
        let names = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]
        return hours.map { r in
            let days = r.days.map { $0.map { names[($0 - 1) % 7] }.joined(separator: ", ") + ": " } ?? "Daily: "
            if r.open == "00:00" && r.close == "23:59" { return days + "open 24 hours" }
            return days + "\(r.open)–\(r.close)"
        }.joined(separator: "\n")
    }
}

enum LeaveReminder {
    /// Schedules a local notification at the "leave lounge by" time.
    static func schedule(loungeName: String, leaveBy: Date, gate: String?) async -> Bool {
        let center = UNUserNotificationCenter.current()
        guard (try? await center.requestAuthorization(options: [.alert, .sound])) == true else { return false }
        let content = UNMutableNotificationContent()
        content.title = "Time to head to your gate"
        content.body = "Leave \(loungeName) now" + (gate.map { " for gate \($0)" } ?? "") + "."
        content.sound = .default
        let secs = max(1, leaveBy.timeIntervalSinceNow)
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: secs, repeats: false)
        let req = UNNotificationRequest(identifier: "leave-lounge", content: content, trigger: trigger)
        return (try? await center.add(req)) != nil
    }

    static func cancel() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ["leave-lounge"])
    }
}
