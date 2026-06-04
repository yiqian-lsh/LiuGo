import Foundation
import UserNotifications

// MARK: - Notification Service
class NotificationService {
    static let shared = NotificationService()
    
    private init() {}
    
    // MARK: - Authorization

    func requestAuthorization(completion: ((Bool) -> Void)? = nil) {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { granted, error in
            if let error = error {
                #if DEBUG
                print("Notification authorization error: \(error.localizedDescription)")
                #endif
            }
            #if DEBUG
            if granted {
                print("通知权限已授权")
            } else {
                print("通知权限被拒绝，请在系统设置中开启")
            }
            #endif
            DispatchQueue.main.async {
                completion?(granted)
            }
        }
    }

    // MARK: - Register Categories

    func registerCategories() {
        // 静止提醒类别
        let endWalkAction = UNNotificationAction(
            identifier: "END_WALK_ACTION",
            title: "结束遛狗",
            options: [.foreground]
        )

        let stationaryCategory = UNNotificationCategory(
            identifier: "STATIONARY_REMINDER",
            actions: [endWalkAction],
            intentIdentifiers: [],
            options: []
        )

        UNUserNotificationCenter.current().setNotificationCategories([
            stationaryCategory
        ])
    }
    
    // MARK: - Immediate Notification (for stationary reminder)
    
    func sendStationaryReminder() {
        let content = UNMutableNotificationContent()
        content.title = "🐕 你好像已经到家了？"
        content.body = "是否结束本次遛狗？"
        content.sound = .default
        content.categoryIdentifier = "STATIONARY_REMINDER"
        
        let request = UNNotificationRequest(
            identifier: "stationary_reminder",
            content: content,
            trigger: nil // 立即发送
        )
        
        UNUserNotificationCenter.current().add(request) { error in
            if let error = error {
                #if DEBUG
                print("Failed to send stationary reminder: \(error.localizedDescription)")
                #endif
            }
        }
    }
    
    // MARK: - Schedule Reminders

    func scheduleWalkReminders(hours: [Int], minutes: [Int], dogName: String = "狗狗") {
        // 保存提醒时间到 UserDefaults（用于判断今天是否需要提醒）
        saveWalkReminderTimes(hours: hours, minutes: minutes)

        UNUserNotificationCenter.current().getPendingNotificationRequests { requests in
            let walkIdentifiers = requests
                .filter { $0.identifier.hasPrefix("walk_reminder") }
                .map { $0.identifier }
            UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: walkIdentifiers)

            for (index, hour) in hours.enumerated() {
                let minute = index < minutes.count ? minutes[index] : 0
                self.scheduleWalkReminder(
                    hour: hour,
                    minute: minute,
                    identifier: "walk_reminder_\(index)",
                    dogName: dogName
                )
            }
        }
    }

    func scheduleWalkReminder(hour: Int, minute: Int, identifier: String = "walk_reminder", dogName: String = "狗狗") {
        let content = UNMutableNotificationContent()
        content.title = "🐕 \(dogName)等你很久了！"
        content.body = getRandomReminderMessage()
        content.sound = .default

        var dateComponents = DateComponents()
        dateComponents.hour = hour
        dateComponents.minute = minute

        let trigger = UNCalendarNotificationTrigger(dateMatching: dateComponents, repeats: true)
        let request = UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)

        UNUserNotificationCenter.current().add(request)
    }

    // MARK: - Remove Notifications

    func removeAllWalkReminders() {
        UNUserNotificationCenter.current().getPendingNotificationRequests { requests in
            let walkIdentifiers = requests
                .filter { $0.identifier.hasPrefix("walk_reminder") }
                .map { $0.identifier }
            UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: walkIdentifiers)
        }
    }

    func removeWalkReminder() {
        removeAllWalkReminders()
    }
    // MARK: - Reminder Suppression (根据遛狗状态取消提醒)

    // 保存提醒时间到 UserDefaults
    private func saveWalkReminderTimes(hours: [Int], minutes: [Int]) {
        UserDefaults.standard.set(hours, forKey: "walk_reminder_hours")
        UserDefaults.standard.set(minutes, forKey: "walk_reminder_minutes")
        // 记录今天设置提醒的时间（用于判断是否需要取消）
        UserDefaults.standard.set(Date(), forKey: "walk_reminders_set_date")
    }

    // 获取已保存的提醒时间
    private func getSavedWalkReminderTimes() -> (hours: [Int], minutes: [Int])? {
        guard UserDefaults.standard.object(forKey: "walk_reminder_hours") != nil else {
            return nil
        }
        let hours = UserDefaults.standard.array(forKey: "walk_reminder_hours") as? [Int] ?? []
        let minutes = UserDefaults.standard.array(forKey: "walk_reminder_minutes") as? [Int] ?? []
        return (hours, minutes)
    }

    // 当今日成功遛狗次数达到强度目标时，取消今天剩余的遛狗提醒
    func cancelWalkRemindersIfNeeded(completedWalkCount: Int, dailyGoal: Int) {
        guard dailyGoal > 0, completedWalkCount >= dailyGoal else { return }
        
        let calendar = Calendar.current

        UNUserNotificationCenter.current().getPendingNotificationRequests { requests in
            let walkReminders = requests.filter { $0.identifier.hasPrefix("walk_reminder") }
            guard !walkReminders.isEmpty else { return }
            
            var identifiersToRemove: [String] = []
            for request in walkReminders {
                guard let trigger = request.trigger as? UNCalendarNotificationTrigger,
                      let nextDate = trigger.nextTriggerDate(),
                      calendar.isDateInToday(nextDate) else {
                    continue
                }
                identifiersToRemove.append(request.identifier)
            }
            
            guard !identifiersToRemove.isEmpty else { return }
            UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: identifiersToRemove)
            #if DEBUG
            print("已取消今天剩余的遛狗提醒：已完成 \(completedWalkCount)/\(dailyGoal) 次")
            #endif
        }
    }

    func suppressRemindersForToday() {
        let calendar = Calendar.current
        UNUserNotificationCenter.current().getPendingNotificationRequests { requests in
            let walkReminders = requests.filter { request in
                guard request.identifier.hasPrefix("walk_reminder"),
                      let trigger = request.trigger as? UNCalendarNotificationTrigger,
                      let nextDate = trigger.nextTriggerDate() else {
                    return false
                }
                return calendar.isDateInToday(nextDate)
            }
            .map { $0.identifier }

            if !walkReminders.isEmpty {
                UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: walkReminders)
                #if DEBUG
                print("已抑制今天的 \(walkReminders.count) 个遛狗提醒")
                #endif
            }
        }
    }

    func restoreWalkRemindersIfNeeded(
        enabled: Bool,
        completedWalkCount: Int,
        dailyGoal: Int,
        dogName: String = "狗狗"
    ) {
        guard enabled, dailyGoal > 0, completedWalkCount < dailyGoal else { return }
        guard let savedTimes = getSavedWalkReminderTimes(), !savedTimes.hours.isEmpty else { return }
        scheduleWalkReminders(hours: savedTimes.hours, minutes: savedTimes.minutes, dogName: dogName)
    }
    
    // MARK: - Random Reminder Messages
    
    private func getRandomReminderMessage() -> String {
        let messages = [
            "主人，我们去散步吧！",
            "外面的世界好精彩，带我出去看看吧~",
            "闻闻新鲜空气，踩踩草地，想想就开心！",
            "我的尾巴已经摇成螺旋桨了！",
            "遛狗也是遛自己，出去走走吧。",
            "外面的花花草草在叫我呢！",
            "走走走，出去玩！",
            "主人～散步时间到啦！",
            "好想出去蹦跶蹦跶~",
            "站起来！穿上外套！带上绳子！出发！",
            "微风吹着好舒服，带我出去感受一下吧~",
            "我闻到隔壁小花的气味了，快带我去追！"
        ]
        return messages.randomElement() ?? messages[0]
    }
}
