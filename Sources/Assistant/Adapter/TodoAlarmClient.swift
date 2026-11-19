import Core
import Foundation
import UserNotifications

public struct TodoAlarmClient: AlarmPort {
    static let titleKey = "assistant.alarm.title"
    static let identifierPrefix = "alfa.todo."

    private let text: any TextPort

    public init(text: any TextPort) {
        self.text = text
    }

    static func shouldAlarm(_ todo: Todo, now: Date) -> Bool {
        guard todo.alarmActive, todo.done == false, let due = todo.dueDate else { return false }
        return due > now
    }

    static func identifier(_ todoID: String) -> String { identifierPrefix + todoID }

    public func reschedule(_ todo: Todo) async {
        guard Self.shouldAlarm(todo, now: Date()), let due = todo.dueDate else {
            await cancel(todoID: todo.id)
            return
        }
        await requestAuthorizationIfNeeded()
        let content = UNMutableNotificationContent()
        content.title = text.text(Self.titleKey, [])
        content.body = todo.title
        content.sound = .default
        let components = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: due)
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
        let request = UNNotificationRequest(identifier: Self.identifier(todo.id), content: content, trigger: trigger)
        do {
            try await UNUserNotificationCenter.current().add(request)
        } catch {
            Log.failure("TodoAlarmUnset", detail: String(describing: error))
        }
    }

    public func cancel(todoID: String) async {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [Self.identifier(todoID)])
    }

    private func requestAuthorizationIfNeeded() async {
        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()
        guard settings.authorizationStatus == .notDetermined else { return }
        do {
            _ = try await center.requestAuthorization(options: [.alert, .sound])
        } catch {
            Log.failure("TodoAlarmUnauthorized", detail: String(describing: error))
        }
    }
}
