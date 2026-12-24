import Foundation
import UserNotifications

enum NotificationManager {
    static func requestPermission() async -> Bool {
        do {
            return try await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])
        } catch {
            return false
        }
    }

    static func scheduleReminder(_ reminder: ProgramReminder) async {
        let granted = await requestPermission()
        guard granted else { return }

        let triggerDate = reminder.startDate.addingTimeInterval(-Double(reminder.leadMinutes * 60))
        guard triggerDate > Date() else { return }

        let content = UNMutableNotificationContent()
        content.title = reminder.channelName
        if reminder.leadMinutes > 0 {
            content.body = "\(reminder.programTitle) starts in \(reminder.leadMinutes) min"
        } else {
            content.body = "\(reminder.programTitle) is starting now"
        }
        content.sound = .default

        let comps = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute, .second], from: triggerDate)
        let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
        let request = UNNotificationRequest(identifier: "lumentv.reminder.\(reminder.programID)", content: content, trigger: trigger)
        try? await UNUserNotificationCenter.current().add(request)
    }

    static func cancelReminder(programID: String) {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ["lumentv.reminder.\(programID)"])
    }
}
