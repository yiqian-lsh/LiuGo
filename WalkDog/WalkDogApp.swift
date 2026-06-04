import SwiftUI
import UserNotifications

@main
struct WalkDogApp: App {
    @StateObject private var dogViewModel = DogViewModel()
    @StateObject private var walkViewModel = WalkViewModel()
    @StateObject private var shopViewModel = ShopViewModel()
    @State private var hasAcceptedPrivacyConsent = StorageService.shared.hasAcceptedPrivacyConsent

    init() {
        if StorageService.shared.hasAcceptedPrivacyConsent {
            StorageService.shared.loadData()
        }

        // 设置通知代理（前台通知显示的关键）
        UNUserNotificationCenter.current().delegate = NotificationDelegate.shared

        // 注册通知类别
        NotificationService.shared.registerCategories()

        if StorageService.shared.hasAcceptedPrivacyConsent {
            restoreWalkReminders()
        }

    }

    var body: some Scene {
        WindowGroup {
            Group {
                if hasAcceptedPrivacyConsent {
                    MainView()
                        .environmentObject(dogViewModel)
                        .environmentObject(walkViewModel)
                        .environmentObject(shopViewModel)
                } else {
                    PrivacyConsentView {
                        StorageService.shared.acceptPrivacyConsent()
                        dogViewModel.refresh()
                        shopViewModel.refresh()
                        restoreWalkReminders()
                        hasAcceptedPrivacyConsent = true
                    }
                }
            }
            .onReceive(NotificationCenter.default.publisher(for: UIApplication.willEnterForegroundNotification)) { _ in
                guard StorageService.shared.hasAcceptedPrivacyConsent else { return }
                StorageService.shared.onAppWillEnterForeground()
                walkViewModel.handleAppWillEnterForeground()
            }
        }
    }

    private func restoreWalkReminders() {
        NotificationService.shared.restoreWalkRemindersIfNeeded(
            enabled: StorageService.shared.user.walkReminderEnabled,
            completedWalkCount: StorageService.shared.todayCompletedWalkCount(),
            dailyGoal: StorageService.shared.user.dailyTaskGoal,
            dogName: StorageService.shared.dog.name
        )
    }
}

private struct PrivacyConsentView: View {
    let onAccept: () -> Void
    @State private var showPolicy = false
    @State private var hasChecked = false

    var body: some View {
        ZStack {
            Color(hex: "d5ec26")
                .ignoresSafeArea()

            Color.white.opacity(0.24)
                .clipShape(Circle())
                .frame(width: 260, height: 260)
                .offset(x: 120, y: -320)
                .ignoresSafeArea()

            Color(hex: "414625").opacity(0.06)
                .clipShape(Circle())
                .frame(width: 210, height: 210)
                .offset(x: -145, y: 300)
                .ignoresSafeArea()

            VStack(spacing: 0) {
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 12) {
                        privacyHero
                        privacySummaryCard
                        policyButton
                        consentButton
                    }
                    .padding(.horizontal, 22)
                    .padding(.top, 6)
                    .padding(.bottom, 12)
                }

                VStack(spacing: 10) {
                    Button {
                        onAccept()
                    } label: {
                        Text("同意并开始使用")
                            .dymonFont(size: 19, weight: .bold)
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 16)
                            .background(hasChecked ? Color(hex: "414625") : Color(hex: "414625").opacity(0.28))
                            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                            .shadow(color: hasChecked ? Color(hex: "414625").opacity(0.22) : .clear, radius: 8, y: 4)
                    }
                    .disabled(!hasChecked)

                    Text("不同意将无法进入 App 使用需要保存记录、定位或提醒的功能。")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(Color(hex: "414625").opacity(0.62))
                        .multilineTextAlignment(.center)
                }
                .padding(22)
                .background(Color(hex: "d5ec26").opacity(0.96))
            }
        }
        .sheet(isPresented: $showPolicy) {
            PrivacyPolicyView()
        }
    }

    private var privacyHero: some View {
        VStack(spacing: 14) {
            AppIconBadge()

            VStack(spacing: 5) {
                Text("欢迎使用 LiuGo")
                    .dymonFont(size: 30, weight: .bold)
                    .foregroundColor(Color(hex: "28312D"))
                    .multilineTextAlignment(.center)
                Text("出发前，先把隐私小约定说清楚。")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(Color(hex: "414625").opacity(0.68))
                    .multilineTextAlignment(.center)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 2)
    }

    private var policyButton: some View {
        Button {
            showPolicy = true
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "doc.text.fill")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundColor(Color(hex: "4E8F6A"))
                    .frame(width: 34, height: 34)
                    .background(Color(hex: "F0F7E8"))
                    .clipShape(Circle())
                Text("查看完整隐私政策")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(Color(hex: "28312D"))
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(Color(hex: "414625").opacity(0.5))
            }
            .padding(14)
            .background(Color.white.opacity(0.94))
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            .shadow(color: Color(hex: "414625").opacity(0.08), radius: 10, y: 4)
        }
    }

    private var consentButton: some View {
        Button {
            withAnimation(.spring(response: 0.24, dampingFraction: 0.78)) {
                hasChecked.toggle()
            }
        } label: {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(hasChecked ? Color(hex: "414625") : Color.white)
                        .frame(width: 24, height: 24)
                        .overlay(
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .stroke(Color(hex: "414625"), lineWidth: 2)
                        )
                    if hasChecked {
                        Image(systemName: "checkmark")
                            .font(.system(size: 13, weight: .black))
                            .foregroundColor(.white)
                    }
                }

                Text("我已阅读并同意《隐私政策》")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(Color(hex: "28312D"))
                    .fixedSize(horizontal: false, vertical: true)

                Spacer()
            }
            .padding(14)
            .background(Color.white.opacity(0.72))
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
    }

    private var privacySummaryCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("隐私小约定")
                .dymonFont(size: 20, weight: .bold)
                .foregroundColor(Color(hex: "28312D"))

            privacySummaryRow(
                icon: "location.fill",
                title: "定位信息",
                text: "用于记录遛狗路线、距离和时长；不开启时无法准确完成遛狗记录。"
            )
            privacySummaryRow(
                icon: "bell.fill",
                title: "通知提醒",
                text: "用于按你设置的时间提醒遛狗，并在遛狗长时间未结束时提醒你处理。"
            )
            privacySummaryRow(
                icon: "internaldrive.fill",
                title: "本地与 iCloud 保存",
                text: "用于保存狗狗、奖励、装扮和任务状态；iCloud 可帮助同一 Apple ID 设备恢复轻量数据。"
            )
            privacySummaryRow(
                icon: "hand.raised.fill",
                title: "不会出售或广告追踪",
                text: "不会出售个人数据，也不会把定位路线用于广告画像。"
            )
        }
        .padding(16)
        .background(Color.white.opacity(0.94))
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .shadow(color: Color(hex: "414625").opacity(0.08), radius: 10, y: 4)
    }

    private func privacySummaryRow(icon: String, title: String, text: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 15, weight: .semibold))
                .foregroundColor(Color(hex: "4E8F6A"))
                .frame(width: 22, height: 22)
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(Color(hex: "28312D"))
                Text(text)
                    .font(.system(size: 12))
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

private struct AppIconBadge: View {
    private var iconName: String? {
        guard
            let icons = Bundle.main.object(forInfoDictionaryKey: "CFBundleIcons") as? [String: Any],
            let primaryIcon = icons["CFBundlePrimaryIcon"] as? [String: Any],
            let iconFiles = primaryIcon["CFBundleIconFiles"] as? [String],
            let lastIcon = iconFiles.last
        else {
            return nil
        }
        return lastIcon
    }

    var body: some View {
        Group {
            if let iconName, let image = UIImage(named: iconName) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
            } else {
                Image("DogHead")
                    .resizable()
                    .scaledToFit()
            }
        }
        .frame(width: 62, height: 62)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(Color.white.opacity(0.9), lineWidth: 2)
        )
        .shadow(color: Color(hex: "414625").opacity(0.14), radius: 8, y: 4)
    }
}

struct PrivacyPolicyView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Group {
                        Text("LiuGo 隐私政策")
                            .dymonFont(size: 26, weight: .bold)
                        Text("更新日期：2026 年 6 月 3 日")
                            .font(.system(size: 13))
                            .foregroundColor(.secondary)
                        Text("LiuGo 是一个无压力、陪伴你遛狗的 App。我们尽量只收集和保存完成核心功能所需要的信息。首次使用时，你需要阅读并同意本隐私政策后再进入 App。")
                            .font(.system(size: 15))
                            .foregroundColor(Color(hex: "333333"))
                            .lineSpacing(4)
                    }

                    policySection("我们会使用哪些信息", [
                        "狗狗名称、段位、遛狗强度等基础设置。",
                        "遛狗记录，包括开始时间、结束时间、距离、时长和路线点。",
                        "签到、每日任务、周挑战、金币、零食、请假条和装扮状态。",
                        "用户设置的遛狗提醒时间。"
                    ])

                    policySection("定位与通知", [
                        "定位只会在你开始遛狗后用于记录路线、距离和时长。",
                        "通知用于遛狗提醒和遛狗过程中的状态提醒，可在 App 设置或系统设置中关闭。"
                    ])

                    policySection("数据保存位置", [
                        "数据主要保存在你的设备本地。",
                        "为了在同一 Apple ID 的设备之间保留基础状态，在你同意隐私政策后，LiuGo 可能使用 Apple iCloud Key-Value Store 同步金币、零食、装扮和狗狗设置等轻量数据。",
                        "完整遛狗路线记录不会作为服务器业务数据上传到我们自有服务器。"
                    ])

                    policySection("我们不会做什么", [
                        "不出售你的个人数据。",
                        "不使用第三方广告追踪。",
                        "不把定位路线用于广告画像。",
                        "不主动向第三方共享你的遛狗记录。"
                    ])

                    policySection("联系方式", [
                        "如果你对隐私政策或数据使用有疑问，请通过邮箱 liugo.support@gmail.com 与我们联系。"
                    ])
                }
                .padding(22)
            }
            .navigationTitle("隐私政策")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("完成") { dismiss() }
                }
            }
        }
    }

    private func policySection(_ title: String, _ items: [String]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.system(size: 17, weight: .bold))
            ForEach(items, id: \.self) { item in
                HStack(alignment: .top, spacing: 7) {
                    Text("•")
                    Text(item)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .font(.system(size: 14))
                .foregroundColor(.secondary)
            }
        }
    }
}

private struct CheckboxToggleStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button {
            configuration.isOn.toggle()
        } label: {
            HStack(alignment: .center, spacing: 10) {
                Image(systemName: configuration.isOn ? "checkmark.square.fill" : "square")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundColor(configuration.isOn ? Color(hex: "4E8F6A") : .secondary)
                configuration.label
                Spacer()
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

private extension ToggleStyle where Self == CheckboxToggleStyle {
    static var checkbox: CheckboxToggleStyle { CheckboxToggleStyle() }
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
    static let walkAutoEnded = Notification.Name("walkAutoEnded")
}
