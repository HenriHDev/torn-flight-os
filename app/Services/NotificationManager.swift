import Foundation
import UserNotifications

/// Schedules LOCAL notifications (no push server, no paid Apple account needed —
/// which is exactly why the app works when sideloaded with a free Apple ID).
final class NotificationManager {
    static let shared = NotificationManager()
    private init() {}

    @discardableResult
    func requestAuth() async -> Bool {
        (try? await UNUserNotificationCenter.current()
            .requestAuthorization(options: [.alert, .sound, .badge])) ?? false
    }

    func authorizationStatus() async -> UNAuthorizationStatus {
        await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
    }

    // MARK: - Trip reminders

    func scheduleTrip(_ trip: TripSchedule) async {
        let lead = TimeInterval(trip.leadMinutes * 60)

        await add(
            id: "trip-\(trip.id)-depart",
            title: "[ FLIGHT ] Time to fly: \(trip.country)",
            body: "Depart now — lands \(Self.time(trip.landing)) at \(trip.city). Buy: \(trip.plannedItems.joined(separator: ", ")).",
            fireAt: trip.departure.addingTimeInterval(-lead)
        )
        await add(
            id: "trip-\(trip.id)-land",
            title: "[ LANDING ] \(trip.city) in \(trip.leadMinutes) min",
            body: "Get ready to shop. Planned: \(trip.plannedItems.joined(separator: ", ")).",
            fireAt: trip.landing.addingTimeInterval(-lead)
        )
        await add(
            id: "trip-\(trip.id)-return",
            title: "[ HOME ] Landing in \(trip.leadMinutes) min",
            body: "Your \(trip.country) run is almost over — time to sell.",
            fireAt: trip.returnLanding.addingTimeInterval(-lead)
        )
    }

    func cancelTrip(_ trip: TripSchedule) {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [
            "trip-\(trip.id)-depart", "trip-\(trip.id)-land", "trip-\(trip.id)-return"
        ])
    }

    // MARK: - Restock reminders

    func scheduleRestock(name: String, minuteOfHour: Int, at tick: Date) async {
        await add(
            id: "restock-next-\(name)",
            title: "[ RESTOCK ] \(name)",
            body: "Torn shops refill on 15-minute ticks — check stock now.",
            fireAt: tick
        )

        let content = UNMutableNotificationContent()
        content.title = "[ RESTOCK ] \(name)"
        content.body = "Daily tick reminder — shops restock on quarter-hour ticks."
        content.sound = .default

        var comps = DateComponents()
        comps.minute = minuteOfHour
        try? await UNUserNotificationCenter.current().add(
            UNNotificationRequest(
                identifier: "restock-daily-\(name)",
                content: content,
                trigger: UNCalendarNotificationTrigger(dateMatching: comps, repeats: true)
            )
        )
    }

    func cancelRestock(name: String) {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [
            "restock-next-\(name)", "restock-daily-\(name)"
        ])
    }

    // MARK: - Cooldown / education / custom reminders

    func scheduleCooldown(key: String, label: String, fireAt: Date) async {
        await add(
            id: "cooldown-\(key)",
            title: "[ COOLDOWN ] \(label) ready",
            body: "Your \(label.lowercased()) cooldown has ended.",
            fireAt: fireAt
        )
    }

    func cancelCooldown(key: String) {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ["cooldown-\(key)"])
    }

    func scheduleEducation(fireAt: Date, courseName: String) async {
        await add(
            id: "education",
            title: "[ EDUCATION ] Course complete",
            body: "\(courseName) has finished. Pick your next course!",
            fireAt: fireAt
        )
    }

    func cancelEducation() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ["education"])
    }

    func scheduleCustom(_ reminder: CustomReminder) async {
        let content = UNMutableNotificationContent()
        content.title = "[ REMINDER ] \(reminder.title)"
        content.body = reminder.note.isEmpty ? "Custom reminder" : reminder.note
        content.sound = .default

        var trigger: UNNotificationTrigger
        switch reminder.repeatRule {
        case .none:
            let interval = reminder.fireAt.timeIntervalSinceNow
            guard interval > 1 else { return }
            trigger = UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false)
        case .daily, .weekly:
            var comps = Calendar.current.dateComponents([.hour, .minute], from: reminder.fireAt)
            if reminder.repeatRule == .weekly {
                comps.weekday = Calendar.current.component(.weekday, from: reminder.fireAt)
            }
            trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: true)
        }
        try? await UNUserNotificationCenter.current().add(
            UNNotificationRequest(identifier: "custom-\(reminder.id)", content: content, trigger: trigger)
        )
    }

    func cancelCustom(_ reminder: CustomReminder) {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ["custom-\(reminder.id)"])
    }

    // MARK: - Helpers

    private func add(id: String, title: String, body: String, fireAt: Date) async {
        let interval = fireAt.timeIntervalSinceNow
        guard interval > 1 else { return }

        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default

        let request = UNNotificationRequest(
            identifier: id,
            content: content,
            trigger: UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false)
        )
        try? await UNUserNotificationCenter.current().add(request)
    }

    static func time(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        return formatter.string(from: date)
    }
}
