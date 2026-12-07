import EditionsCore
import Foundation
import UserNotifications

/// A reminder on the phone when each of the reader's editions is ready (the owner, Dec. 6, 2026: "reminders for
/// when the early and late editions are ready. With adjustments available by the user for exact timing"): one
/// a day at the edition's time, for the editions the reader keeps reminders on for. Made on the phone itself,
/// so they come without a connection, and set again whenever the times change.
enum EditionReminders {
    private static func id(_ e: EditionSchedule.Edition) -> String { "edition-\(e.rawValue)" }

    /// Sets the phone's reminders to the reader's times. `ask`: ask the reader's permission first, if they
    /// haven't been asked (only from the settings sheet, so they know why). Returns whether the phone lets the
    /// app remind them: "allowed", "denied" or "not asked".
    @discardableResult
    static func sync(_ schedule: EditionSchedule, ask: Bool) async -> String {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: EditionSchedule.Edition.allCases.map(id))
        var status: UNAuthorizationStatus = await center.notificationSettings().authorizationStatus
        let wanted = schedule.reminded
        if ask, status == .notDetermined, !wanted.isEmpty {
            _ = try? await center.requestAuthorization(options: [.alert, .sound])
            status = await center.notificationSettings().authorizationStatus
        }
        guard allowed(status) else { return name(status) }
        for (edition, at) in wanted {
            let content = UNMutableNotificationContent()
            content.title = "Your \(edition.title) is ready"
            content.body = body(edition)
            content.sound = .default
            content.userInfo = ["edition": edition.rawValue]
            var time = DateComponents()
            time.hour = at / 60
            time.minute = at % 60
            let trigger = UNCalendarNotificationTrigger(dateMatching: time, repeats: true)
            try? await center.add(UNNotificationRequest(identifier: id(edition), content: content, trigger: trigger))
        }
        return "allowed"
    }

    /// Whether the phone lets the app remind the reader, without asking.
    static func status() async -> String {
        name(await UNUserNotificationCenter.current().notificationSettings().authorizationStatus)
    }

    private static func allowed(_ s: UNAuthorizationStatus) -> Bool {
        s == .authorized || s == .provisional || s == .ephemeral
    }

    private static func name(_ s: UNAuthorizationStatus) -> String {
        if allowed(s) { return "allowed" }
        return s == .denied ? "denied" : "not asked"
    }

    static func body(_ e: EditionSchedule.Edition) -> String {
        switch e {
        case .early: return "This morning’s news, in \(e.size) stories."
        case .late: return "This afternoon’s news, in \(e.size) stories."
        case .daily: return "Today’s news, in \(e.size) stories."
        }
    }
}

/// Shows a reminder that comes while the app is open, and brings up the new edition when the reader taps one.
final class ReminderDelegate: NSObject, UNUserNotificationCenterDelegate {
    static let shared = ReminderDelegate()

    /// What a tap on a reminder does: the edition due now.
    var opened: (@MainActor () -> Void)?

    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .sound])
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
                                withCompletionHandler completionHandler: @escaping () -> Void) {
        let edition: String = response.notification.request.content.userInfo["edition"] as? String ?? ""
        Task { @MainActor in
            EventRecorder.shared.record("reminder_opened", ["edition": .text(edition)])
            self.opened?()
            completionHandler()
        }
    }
}
