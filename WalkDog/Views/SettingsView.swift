import SwiftUI
import UserNotifications

struct SettingsView: View {
    @Environment(\.dismiss) var dismiss
    
    @State private var reminderEnabled = true
    @State private var dogName: String = ""
    @State private var dogRank: DogRank = .small
    @State private var dogIntensity: DogIntensity = .one
    @State private var notificationStatus: UNAuthorizationStatus = .notDetermined
    
    // 提醒时间数组
    @State private var reminderHours: [Int] = [9]
    @State private var reminderMinutes: [Int] = [0]
    
    private let storage = StorageService.shared
    
    var body: some View {
        NavigationView {
            Form {
                // 狗狗信息
                Section("狗狗信息") {
                    HStack {
                        Text("名字")
                        Spacer()
                        TextField("名字", text: $dogName)
                            .multilineTextAlignment(.trailing)
                            .foregroundColor(.blue)
                            .onChange(of: dogName) { _, newValue in
                                let trimmed = newValue.trimmingCharacters(in: .whitespacesAndNewlines)
                                if !trimmed.isEmpty {
                                    storage.dog.name = trimmed
                                    storage.saveData()
                                }
                            }
                    }
                    
                    NavigationLink {
                        List {
                            ForEach(DogRank.allCases, id: \.self) { rank in
                                Button {
                                    dogRank = rank
                                    storage.dog.rank = rank
                                    storage.saveData()
                                } label: {
                                    HStack {
                                        VStack(alignment: .leading, spacing: 3) {
                                            Text(rank.rawValue)
                                                .foregroundColor(.primary)
                                            Text(rank.description)
                                                .font(.system(size: 13))
                                                .foregroundColor(.gray)
                                        }
                                        Spacer()
                                        if rank == dogRank {
                                            Image(systemName: "checkmark")
                                                .foregroundColor(.blue)
                                        }
                                    }
                                }
                            }
                        }
                        .navigationTitle("选择段位")
                        .navigationBarTitleDisplayMode(.inline)
                    } label: {
                        HStack {
                            Text("段位")
                                .foregroundColor(.primary)
                            Spacer()
                            Text(dogRank.rawValue)
                                .foregroundColor(.gray)
                        }
                    }
                    
                    NavigationLink {
                        List {
                            ForEach(DogIntensity.allCases, id: \.self) { intensity in
                                Button {
                                    dogIntensity = intensity
                                    storage.dog.intensity = intensity
                                    storage.user.dailyTaskGoal = intensity.intValue
                                    storage.saveData()
                                    updateReminderCount(for: intensity)
                                } label: {
                                    HStack {
                                        VStack(alignment: .leading, spacing: 3) {
                                            Text(intensity.rawValue)
                                                .foregroundColor(.primary)
                                            Text(intensity.description)
                                                .font(.system(size: 13))
                                                .foregroundColor(.gray)
                                        }
                                        Spacer()
                                        if intensity == dogIntensity {
                                            Image(systemName: "checkmark")
                                                .foregroundColor(.blue)
                                        }
                                    }
                                }
                            }
                        }
                        .navigationTitle("选择强度")
                        .navigationBarTitleDisplayMode(.inline)
                    } label: {
                        HStack {
                            Text("强度")
                                .foregroundColor(.primary)
                            Spacer()
                            Text(dogIntensity.rawValue)
                                .foregroundColor(.gray)
                        }
                    }
                }
                
                // 遛狗提醒
                Section("遛狗提醒") {
                    notificationPermissionGuide
                    
                    Toggle("开启提醒", isOn: $reminderEnabled)
                        .onChange(of: reminderEnabled) { _, newValue in
                            storage.user.walkReminderEnabled = newValue
                            storage.saveData()
                            if newValue {
                                scheduleAllReminders()
                            } else {
                                NotificationService.shared.removeAllWalkReminders()
                            }
                        }
                    
                    if reminderEnabled {
                        ForEach(0..<reminderHours.count, id: \.self) { index in
                            HStack {
                                Text("提醒时间\(index + 1)")
                                Spacer()
                                DatePicker("", selection: Binding(
                                    get: { reminderDate(for: index) },
                                    set: { newDate in
                                        let components = Calendar.current.dateComponents([.hour, .minute], from: newDate)
                                        reminderHours[index] = components.hour ?? 9
                                        reminderMinutes[index] = components.minute ?? 0
                                        saveReminders()
                                        scheduleAllReminders()
                                    }
                                ), displayedComponents: .hourAndMinute)
                                .labelsHidden()
                            }
                        }
                        
                        // 3+ 强度时显示添加按钮
                        if dogIntensity == .threePlus {
                            Button(action: {
                                reminderHours.append(12)
                                reminderMinutes.append(0)
                                saveReminders()
                                if reminderEnabled {
                                    scheduleAllReminders()
                                }
                            }) {
                                HStack {
                                    Image(systemName: "plus.circle.fill")
                                    Text("添加更多提醒")
                                }
                            }
                        }
                    }
                }
                
                // 外出寄养
                Section("外出寄养") {
                    Toggle("寄养", isOn: Binding(
                        get: { storage.dog.isFostering },
                        set: { newValue in
                            storage.dog.isFostering = newValue
                            storage.saveData()
                        }
                    ))
                }
                
                // 关于
                Section("关于") {
                    NavigationLink {
                        PrivacyPolicyView()
                    } label: {
                        Text("隐私政策")
                    }

                    HStack {
                        Text("版本")
                        Spacer()
                        Text("1.0.0")
                            .foregroundColor(.gray)
                    }
                }
            }
            .navigationTitle("设置")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("完成") { dismiss() }
                }
            }
            .onAppear {
                loadSettings()
                refreshNotificationAuthorization()
            }
        }
    }
    
    private var notificationPermissionGuide: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: notificationIconName)
                    .foregroundColor(notificationStatus == .authorized ? .green : .orange)
                Text(notificationStatusTitle)
                    .font(.system(size: 14, weight: .semibold))
            }
            
            Text(notificationStatusMessage)
                .font(.system(size: 12))
                .foregroundColor(.secondary)
            
            if notificationStatus == .notDetermined {
                Button("开启通知") {
                    NotificationService.shared.requestAuthorization { _ in
                        refreshNotificationAuthorization()
                        if reminderEnabled {
                            scheduleAllReminders()
                        }
                    }
                }
                .font(.system(size: 13, weight: .semibold))
            } else if notificationStatus == .denied {
                Button("去系统设置开启") {
                    openAppSettings()
                }
                .font(.system(size: 13, weight: .semibold))
            }
        }
        .padding(.vertical, 4)
    }
    
    private var notificationIconName: String {
        switch notificationStatus {
        case .authorized, .provisional, .ephemeral:
            return "bell.fill"
        case .denied:
            return "bell.slash.fill"
        case .notDetermined:
            return "bell.badge.fill"
        @unknown default:
            return "bell.fill"
        }
    }
    
    private var notificationStatusTitle: String {
        switch notificationStatus {
        case .authorized, .provisional, .ephemeral:
            return "提醒可以正常送达"
        case .denied:
            return "通知权限没有打开"
        case .notDetermined:
            return "还没有开启通知"
        @unknown default:
            return "通知状态待确认"
        }
    }
    
    private var notificationStatusMessage: String {
        switch notificationStatus {
        case .authorized, .provisional, .ephemeral:
            return "LiuGo 会在你设定的时间温柔提醒你带狗狗出门。"
        case .denied:
            return "如果不开启通知，遛狗提醒不会弹出。你可以在系统设置里重新打开。"
        case .notDetermined:
            return "开启后，LiuGo 才能按你设置的时间提醒遛狗。"
        @unknown default:
            return "如果提醒没有出现，可以到系统设置检查通知权限。"
        }
    }
    
    private func refreshNotificationAuthorization() {
        UNUserNotificationCenter.current().getNotificationSettings { settings in
            DispatchQueue.main.async {
                notificationStatus = settings.authorizationStatus
            }
        }
    }
    
    private func openAppSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(url)
    }
    
    private func loadSettings() {
        dogName = storage.dog.name
        dogRank = storage.dog.rank
        dogIntensity = storage.dog.intensity
        reminderEnabled = storage.user.walkReminderEnabled
        
        // 加载提醒时间
        reminderHours = storage.user.reminderHours.isEmpty ? [9] : storage.user.reminderHours
        reminderMinutes = storage.user.reminderMinutes.isEmpty ? [0] : storage.user.reminderMinutes
    }
    
    private func updateReminderCount(for intensity: DogIntensity) {
        switch intensity {
        case .one:
            reminderHours = [reminderHours.first ?? 9]
            reminderMinutes = [reminderMinutes.first ?? 0]
        case .two:
            if reminderHours.count < 2 {
                reminderHours.append(12)
                reminderMinutes.append(0)
            } else {
                reminderHours = Array(reminderHours.prefix(2))
                reminderMinutes = Array(reminderMinutes.prefix(2))
            }
        case .three:
            while reminderHours.count < 3 {
                reminderHours.append(18)
                reminderMinutes.append(0)
            }
            reminderHours = Array(reminderHours.prefix(3))
            reminderMinutes = Array(reminderMinutes.prefix(3))
        case .threePlus:
            // 3+ 保持所有提醒时间，让用户自己添加
            break
        }
        saveReminders()
        if reminderEnabled {
            scheduleAllReminders()
        }
    }
    
    private func saveReminders() {
        storage.user.reminderHours = reminderHours
        storage.user.reminderMinutes = reminderMinutes
        storage.saveData()
    }
    
    private func scheduleAllReminders() {
        switch notificationStatus {
        case .authorized, .provisional, .ephemeral:
            NotificationService.shared.scheduleWalkReminders(hours: reminderHours, minutes: reminderMinutes, dogName: dogName)
        case .notDetermined:
            NotificationService.shared.requestAuthorization { granted in
                refreshNotificationAuthorization()
                if granted {
                    NotificationService.shared.scheduleWalkReminders(hours: reminderHours, minutes: reminderMinutes, dogName: dogName)
                }
            }
        case .denied:
            refreshNotificationAuthorization()
        @unknown default:
            refreshNotificationAuthorization()
        }
    }
    
    private func reminderDate(for index: Int) -> Date {
        var components = DateComponents()
        components.hour = index < reminderHours.count ? reminderHours[index] : 9
        components.minute = index < reminderMinutes.count ? reminderMinutes[index] : 0
        return Calendar.current.date(from: components) ?? Date()
    }

    
}

struct SettingsView_Previews: PreviewProvider {
    static var previews: some View {
        SettingsView()
    }
}
