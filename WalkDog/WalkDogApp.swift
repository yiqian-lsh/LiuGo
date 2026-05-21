import SwiftUI
import UserNotifications

@main
struct WalkDogApp: App {
    @StateObject private var dogViewModel = DogViewModel()
    @StateObject private var walkViewModel = WalkViewModel()
    @StateObject private var shopViewModel = ShopViewModel()

    init() {
        // 初始化存储服务
        StorageService.shared.loadData()

        // 设置通知代理（前台通知显示的关键）
        UNUserNotificationCenter.current().delegate = NotificationDelegate.shared

        // 注册通知类别
        NotificationService.shared.registerCategories()

        // 刷新已排队的提醒，确保通知使用当前正式名称。
        NotificationService.shared.restoreWalkRemindersIfNeeded(
            enabled: StorageService.shared.user.walkReminderEnabled,
            completedWalkCount: StorageService.shared.todayCompletedWalkCount(),
            dailyGoal: StorageService.shared.user.dailyTaskGoal,
            dogName: StorageService.shared.dog.name
        )

    }

    var body: some Scene {
        WindowGroup {
            MainView()
                .environmentObject(dogViewModel)
                .environmentObject(walkViewModel)
                .environmentObject(shopViewModel)
                .onReceive(NotificationCenter.default.publisher(for: UIApplication.willEnterForegroundNotification)) { _ in
                    StorageService.shared.onAppWillEnterForeground()
                }
        }
    }
}

// MARK: - Notification Delegate
class NotificationDelegate: NSObject, UNUserNotificationCenterDelegate {

    static let shared = NotificationDelegate()

    private override init() {
        super.init()
    }

    // MARK: - 前台接收通知（显示在通知中心）
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        // 让通知在通知中心显示，同时播放声音
        completionHandler([.banner, .sound])
    }

    // MARK: - 用户点击通知
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let categoryIdentifier = response.notification.request.content.categoryIdentifier
        let actionIdentifier = response.actionIdentifier

        if categoryIdentifier == "STATIONARY_REMINDER" {
            // 处理静止提醒的点击
            if actionIdentifier == "END_WALK_ACTION" {
                // 用户点击了"结束遛狗"
                UserDefaults.standard.set(true, forKey: "pending_end_walk_from_notification")
                NotificationCenter.default.post(name: .endWalkFromNotification, object: nil)
            }
        }

        completionHandler()
    }
}

extension Notification.Name {
    static let endWalkFromNotification = Notification.Name("endWalkFromNotification")
}
