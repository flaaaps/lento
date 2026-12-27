import LentoCore
import UserNotifications

protocol ReminderService: AnyObject {
    func permission() async -> PermissionState
    func requestAccess() async -> PermissionState
    /// Replaces everything that is pending with this plan.
    func replace(with reminders: [PlannedReminder]) async
    func removeAll() async
}

final class UserNotificationService: ReminderService {
    static let category = "session"
    static let snoozeAction = "snooze"
    static let snoozePrefix = "snooze-"

    private let center = UNUserNotificationCenter.current()

    func permission() async -> PermissionState {
        switch await center.notificationSettings().authorizationStatus {
        case .authorized, .provisional, .ephemeral: .granted
        case .notDetermined: .notAsked
        default: .denied
        }
    }

    func requestAccess() async -> PermissionState {
        _ = try? await center.requestAuthorization(options: [.alert, .sound])
        return await permission()
    }

    func replace(with reminders: [PlannedReminder]) async {
        registerActions()
        // A reminder someone snoozed is their own request and survives replanning.
        let stale = await center.pendingNotificationRequests().map(\.identifier).filter { !$0.hasPrefix(Self.snoozePrefix) }
        center.removePendingNotificationRequests(withIdentifiers: stale)
        for reminder in reminders {
            let content = UNMutableNotificationContent()
            content.title = "lento."
            content.body = Copy.reminder(reminder)
            content.sound = nil
            content.interruptionLevel = .active
            content.categoryIdentifier = Self.category
            content.userInfo = ["link": SessionLink(protocolID: reminder.protocolID, minutes: reminder.minutes, source: .routine).url.absoluteString]
            let parts = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute, .second, .timeZone], from: reminder.date)
            try? await center.add(UNNotificationRequest(identifier: reminder.id, content: content, trigger: UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)))
        }
    }

    func removeAll() async {
        center.removeAllPendingNotificationRequests()
        center.removeAllDeliveredNotifications()
    }

    private func registerActions() {
        let snooze = UNNotificationAction(identifier: Self.snoozeAction, title: String(localized: "Later"), options: [])
        center.setNotificationCategories([UNNotificationCategory(identifier: Self.category, actions: [snooze], intentIdentifiers: [])])
    }
}

/// Receives taps on reminders and hands them to the router.
final class ReminderDelegate: NSObject, UNUserNotificationCenterDelegate {
    var open: ((URL) -> Void)?
    var snoozeMinutes: () -> Int = { 15 }

    // The versions with completion handlers, because UIKit expects the answer on the thread it asked on.
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse, withCompletionHandler completionHandler: @escaping () -> Void) {
        let link = (response.notification.request.content.userInfo["link"] as? String).flatMap(URL.init(string:))
        let body = response.notification.request.content.body
        let action = response.actionIdentifier
        if Thread.isMainThread {
            MainActor.assumeIsolated { handle(action: action, link: link, body: body) }
        } else {
            Task { @MainActor in handle(action: action, link: link, body: body) }
        }
        completionHandler()
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification, withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        // Someone who already has the app open does not need to be called over.
        completionHandler([])
    }

    func handle(action: String, link: URL?, body: String) {
        switch action {
        case UserNotificationService.snoozeAction:
            let content = UNMutableNotificationContent()
            content.title = "lento."
            content.body = body
            content.categoryIdentifier = UserNotificationService.category
            content.userInfo = link.map { ["link": $0.absoluteString] } ?? [:]
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: Double(max(1, snoozeMinutes())) * 60, repeats: false)
            UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: UserNotificationService.snoozePrefix + UUID().uuidString, content: content, trigger: trigger), withCompletionHandler: nil)
        case UNNotificationDefaultActionIdentifier:
            if let link { open?(link) }
        default: break
        }
    }
}
