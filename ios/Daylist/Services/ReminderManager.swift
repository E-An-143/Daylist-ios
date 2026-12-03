import Foundation
import Observation
import UserNotifications

@Observable
@MainActor
final class ReminderManager {
    private static let enabledKey = "daylist.reminder.enabled"
    private static let hourKey = "daylist.reminder.hour"
    private static let minuteKey = "daylist.reminder.minute"
    private static let notificationID = "daylist.daily.reminder"

    var isEnabled: Bool {
        didSet {
            UserDefaults.standard.set(isEnabled, forKey: Self.enabledKey)
        }
    }

    var hour: Int {
        didSet {
            UserDefaults.standard.set(hour, forKey: Self.hourKey)
        }
    }

    var minute: Int {
        didSet {
            UserDefaults.standard.set(minute, forKey: Self.minuteKey)
        }
    }

    var authorizationDenied: Bool = false

    init() {
        let defaults = UserDefaults.standard
        self.isEnabled = defaults.bool(forKey: Self.enabledKey)
        let savedHour = defaults.object(forKey: Self.hourKey) as? Int
        let savedMinute = defaults.object(forKey: Self.minuteKey) as? Int
        self.hour = savedHour ?? 9
        self.minute = savedMinute ?? 0
    }

    var reminderTime: Date {
        get {
            var comps = DateComponents()
            comps.hour = hour
            comps.minute = minute
            return Calendar.current.date(from: comps) ?? Date()
        }
        set {
            let comps = Calendar.current.dateComponents([.hour, .minute], from: newValue)
            hour = comps.hour ?? 9
            minute = comps.minute ?? 0
        }
    }

    func syncSchedule(todayPendingCount: Int, overdueCount: Int) async {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [Self.notificationID])
        guard isEnabled else { return }

        let settings = await center.notificationSettings()
        if settings.authorizationStatus == .notDetermined {
            let granted = (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
            if !granted {
                authorizationDenied = true
                isEnabled = false
                return
            }
        } else if settings.authorizationStatus == .denied {
            authorizationDenied = true
            isEnabled = false
            return
        }

        authorizationDenied = false

        let content = UNMutableNotificationContent()
        content.title = "待办 · 今日提醒"
        if overdueCount > 0 && todayPendingCount > 0 {
            content.body = "今天有 \(todayPendingCount) 项待办，另有 \(overdueCount) 项超期未完成。"
        } else if overdueCount > 0 {
            content.body = "还有 \(overdueCount) 项超期待办等待处理。"
        } else if todayPendingCount > 0 {
            content.body = "今天安排了 \(todayPendingCount) 项待办，祝你顺利完成。"
        } else {
            content.body = "打开「待办」规划今天的事项吧。"
        }
        content.sound = .default

        var comps = DateComponents()
        comps.hour = hour
        comps.minute = minute
        let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: true)
        let request = UNNotificationRequest(identifier: Self.notificationID, content: content, trigger: trigger)
        try? await center.add(request)
    }
}
