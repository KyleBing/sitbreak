import Foundation
import UserNotifications

final class NotificationScheduler: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationScheduler()

    static let categoryID = "SIT_BREAK"
    static let doneID = "DONE"
    static let snoozeID = "SNOOZE"
    static let muteID = "MUTE"

    var onCommand: ((SessionCommand) -> Void)?
    @MainActor var authorizationText = "通知权限检查中"

    func configure() {
        let center = UNUserNotificationCenter.current()
        center.delegate = self

        let done = UNNotificationAction(identifier: Self.doneID, title: "已活动", options: [.foreground])
        let snooze = UNNotificationAction(identifier: Self.snoozeID, title: "稍后", options: [])
        let mute = UNNotificationAction(identifier: Self.muteID, title: "今天先不用", options: [])
        let category = UNNotificationCategory(
            identifier: Self.categoryID,
            actions: [done, snooze, mute],
            intentIdentifiers: [],
            options: []
        )
        center.setNotificationCategories([category])
    }

    func requestPermission() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { [weak self] _, _ in
            self?.refreshAuthorization()
        }
        refreshAuthorization()
    }

    func refreshAuthorization() {
        UNUserNotificationCenter.current().getNotificationSettings { [weak self] settings in
            let text: String
            switch settings.authorizationStatus {
            case .authorized, .provisional, .ephemeral:
                text = "通知已开启"
            case .denied:
                text = "通知未开启，请到系统设置里打开"
            default:
                text = "通知权限未决定"
            }
            Task { @MainActor in
                self?.authorizationText = text
            }
        }
    }

    func scheduleReminder(after seconds: TimeInterval, restMinutes: Int) {
        cancelReminder()
        guard seconds > 0 else {
            deliverNow(restMinutes: restMinutes)
            return
        }

        let content = UNMutableNotificationContent()
        content.title = "该起来走走了"
        content.body = "已经坐了一段时间，起来活动 \(restMinutes) 分钟。"
        content.sound = .default
        content.categoryIdentifier = Self.categoryID

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(1, seconds), repeats: false)
        let request = UNNotificationRequest(identifier: "sit-break-reminder", content: content, trigger: trigger)
        UNUserNotificationCenter.current().add(request)
    }

    func deliverNow(restMinutes: Int) {
        let content = UNMutableNotificationContent()
        content.title = "该起来走走了"
        content.body = "已经坐了一段时间，起来活动 \(restMinutes) 分钟。"
        content.sound = .default
        content.categoryIdentifier = Self.categoryID
        let request = UNNotificationRequest(identifier: "sit-break-reminder-now", content: content, trigger: nil)

        UNUserNotificationCenter.current().getNotificationSettings { settings in
            switch settings.authorizationStatus {
            case .authorized, .provisional, .ephemeral:
                UNUserNotificationCenter.current().add(request)
            case .notDetermined:
                UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
                    if granted {
                        UNUserNotificationCenter.current().add(request)
                    }
                }
            default:
                break
            }
            self.refreshAuthorization()
        }
    }

    func cancelReminder() {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: ["sit-break-reminder", "sit-break-reminder-now"])
        center.removeDeliveredNotifications(withIdentifiers: ["sit-break-reminder", "sit-break-reminder-now"])
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .sound, .list]
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse
    ) async {
        let command: SessionCommand?
        switch response.actionIdentifier {
        case Self.doneID, UNNotificationDefaultActionIdentifier:
            command = response.actionIdentifier == Self.doneID ? .done : nil
        case Self.snoozeID:
            command = .snooze
        case Self.muteID:
            command = .muteToday
        default:
            command = nil
        }
        if let command {
            await MainActor.run {
                onCommand?(command)
            }
        }
    }
}
