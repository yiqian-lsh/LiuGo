import SwiftUI

struct SignInViewStyle {
    /// 主题色 - 温暖狗爪色调
    static let pawColor = Color(red: 0.94, green: 0.54, blue: 0.08)
    static let backgroundColor = Color(.systemGroupedBackground)
    static let cardBackground = Color(.secondarySystemGroupedBackground)
    static let textPrimary = Color(.label)
    static let textSecondary = Color(.secondaryLabel)
    static let accentGreen = Color(red: 0.30, green: 0.75, blue: 0.30)
    static let inactiveGray = Color(.separator)
    static let gridLineColor = Color(.separator)
}

struct SignInView: View {
    @Environment(\.dismiss) var dismiss
    @EnvironmentObject var shopVM: ShopViewModel
    private let storage = StorageService.shared

    @State private var currentMonth: Date = Date()
    @State private var signedDates: Set<String> = []
    @State private var signInViewId: UUID = UUID()

    // 签到奖励弹窗
    @State private var showRewardAlert = false
    @State private var pendingReward: Int = 0
    @State private var pendingRewardDays: Int = 0

    private let calendar = Calendar.current

    // 今天是否已签到(遛狗结束自动签到)
    private var hasSignedInToday: Bool {
        if let lastDate = storage.user.lastSignInDate {
            return calendar.isDateInToday(lastDate)
        }
        return false
    }

    // 今天是否有里程碑奖励待领取（检查所有已达标但未领取的里程碑）
    private var hasPendingMilestone: Bool {
        guard hasSignedInToday else { return false }
        return SignInMilestone.milestones.contains { milestone in
            storage.user.streakDays >= milestone.days
                && !storage.user.claimedMilestoneDays.contains(milestone.days)
        }
    }
    
    // 当前待领取里程碑的天数（最早未领取的那个）
    private var pendingMilestoneDays: Int {
        return SignInMilestone.milestones.first(where: {
            storage.user.streakDays >= $0.days
                && !storage.user.claimedMilestoneDays.contains($0.days)
        })?.days ?? 0
    }
    
    // 待领取的金币数
    private var pendingCoinReward: Int {
        guard hasPendingMilestone else { return 0 }
        return SignInMilestone.reward(for: pendingMilestoneDays)
    }

    private var milestoneScrollAnchorDays: Int {
        let milestones = SignInMilestone.milestones
        let claimedDays = Set(storage.user.claimedMilestoneDays)
        let anchorIndex = milestones.lastIndex { claimedDays.contains($0.days) } ?? 0
        return milestones[anchorIndex].days
    }

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 16) {
                    // 连续天数 + 待领取奖励
                    streakSection

                    // 周挑战
                    weeklyChallengesCard

                    // 月历网格
                    calendarCard

                    // 签到里程碑
                    milestoneCard

                    // 总统计数据(精简版)
                    statsCard
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 24)
            }
            .background(SignInViewStyle.backgroundColor)
            .navigationTitle("签到中心")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("完成") { dismiss() }
                }
            }
            .onAppear {
                buildSignedDates()
                storage.ensureWeeklyChallengesReady()
            }
            // 签到奖励弹窗
            .alert("签到奖励", isPresented: $showRewardAlert) {
                Button("领取", role: .cancel) {
                    storage.claimSignInMilestoneReward(pendingReward)
                    pendingReward = 0
                    shopVM.refresh()
                    signInViewId = UUID()
                }
            } message: {
                Text("恭喜你签到满 \(pendingRewardDays) 天!\n获得 + \(pendingReward) 便便金币")
            }
        }
        .id(signInViewId)
    }

    // MARK: - Build signed dates
    private func buildSignedDates() {
        signedDates = []
        for d in storage.user.signInHistory {
            let key = dateKey(d)
            signedDates.insert(key)
        }
    }

    private func dateKey(_ date: Date) -> String {
        let comps = calendar.dateComponents([.year, .month, .day], from: date)
        return "\(comps.year!)-\(comps.month!)-\(comps.day!)"
    }

    // MARK: - 连续天数 + 待领取奖励
    private var streakSection: some View {
        VStack(spacing: 12) {
            // 连续天数展示
            HStack(spacing: 8) {
                Image("WalkTrailIcon")
                    .resizable()
                    .frame(width: 60, height: 60)
                Text("已连续签到")
                    .font(.system(size: 16))
                    .foregroundColor(SignInViewStyle.textSecondary)
                Text("\(storage.user.streakDays)")
                    .font(.system(size: 40, weight: .heavy))
                    .foregroundColor(.orange)
                Text("天")
                    .font(.system(size: 16))
                    .foregroundColor(SignInViewStyle.textSecondary)
            }
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity)
            .background(Color.orange.opacity(0.08))
            .cornerRadius(16)

            // 待领取奖励区域
            if hasPendingMilestone {
                Button(action: doClaimReward) {
                    HStack(spacing: 10) {
                        Image("gift_claimed")
                            .resizable()
                            .frame(width: 32, height: 32)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("签到满 \(pendingMilestoneDays) 天奖励")
                                .font(.system(size: 14, weight: .medium))
                            HStack(spacing: 4) {
                                Image("emoji_coin")
                                    .resizable()
                                    .frame(width: 14, height: 14)
                                Text("+\(pendingCoinReward)")
                                    .font(.system(size: 16, weight: .bold))
                                Text("便便金币")
                                    .font(.system(size: 13))
                            }
                        }
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.system(size: 14, weight: .bold))
                    }
                    .foregroundColor(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .background(
                        LinearGradient(
                            colors: [Color(hex: "f5a623"), Color.orange],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .cornerRadius(16)
                    .shadow(color: .orange.opacity(0.3), radius: 6, y: 3)
                }
                .transition(.opacity)
            } else if hasPendingTodayMilestone {
                // 已领取提示
                HStack(spacing: 6) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 16))
                        .foregroundColor(.green)
                    Text("今日奖励已领取")
                        .font(.system(size: 15))
                        .foregroundColor(.green)
                }
                .padding(.vertical, 8)
                .padding(.horizontal, 20)
                .background(Color.green.opacity(0.08))
                .cornerRadius(20)
            } else if hasSignedInToday {
                // 已签到但无里程碑奖励
                HStack(spacing: 6) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 16))
                        .foregroundColor(.green)
                    Text("今日已签到")
                        .font(.system(size: 15))
                        .foregroundColor(.green)
                }
                .padding(.vertical, 8)
                .padding(.horizontal, 20)
                .background(Color.green.opacity(0.08))
                .cornerRadius(20)
            } else {
                // 今天还没签到(遛狗会自动签到)
                HStack(spacing: 6) {
                    Image(systemName: "clock.fill")
                        .font(.system(size: 14))
                        .foregroundColor(SignInViewStyle.textSecondary)
                    Text("完成遛狗后自动签到")
                        .font(.system(size: 14))
                        .foregroundColor(SignInViewStyle.textSecondary)
                }
                .padding(.vertical, 8)
                .padding(.horizontal, 20)
                .background(SignInViewStyle.inactiveGray.opacity(0.15))
                .cornerRadius(20)
            }
        }
    }

    // 今天签到是否有里程碑已领取
    private var hasPendingTodayMilestone: Bool {
        guard hasSignedInToday else { return false }
        let milestoneDays = SignInMilestone.milestones
            .filter { $0.days == storage.user.streakDays }
            .map { $0.days }
        guard let day = milestoneDays.first else { return false }
        return storage.user.claimedMilestoneDays.contains(day)
    }
    
    // MARK: - 领取奖励
    private func doClaimReward() {
        let reward = pendingCoinReward
        guard reward > 0 else { return }
        pendingReward = reward
        pendingRewardDays = pendingMilestoneDays
        showRewardAlert = true
    }

    // MARK: - Calendar Grid
    private var calendarCard: some View {
        VStack(spacing: 12) {
            // 月份切换
            HStack {
                Button {
                    withAnimation { currentMonth = calendar.date(byAdding: .month, value: -1, to: currentMonth) ?? currentMonth }
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(SignInViewStyle.pawColor)
                }

                Spacer()

                Text(monthYearString(from: currentMonth))
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(SignInViewStyle.textPrimary)

                Spacer()

                Button {
                    withAnimation { currentMonth = calendar.date(byAdding: .month, value: 1, to: currentMonth) ?? currentMonth }
                } label: {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(SignInViewStyle.pawColor)
                }
            }
            .padding(.horizontal, 4)

            // 星期头
            HStack(spacing: 0) {
                ForEach(["日", "一", "二", "三", "四", "五", "六"], id: \.self) { day in
                    Text(day)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(SignInViewStyle.textSecondary)
                        .frame(maxWidth: .infinity)
                }
            }

            // 日期网格
            let days = generateDays()
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: 7), spacing: 0) {
                ForEach(0..<days.startWeekday, id: \.self) { _ in
                    Color.clear
                        .aspectRatio(1, contentMode: .fit)
                }
                ForEach(days.dates, id: \.self) { date in
                    dayCell(date: date)
                }
            }
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(SignInViewStyle.gridLineColor, lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: 12))
        }
        .padding(16)
        .background(SignInViewStyle.cardBackground)
        .cornerRadius(20)
        .shadow(color: .black.opacity(0.04), radius: 4, y: 2)
    }

    // MARK: - Day Cell
    private func dayCell(date: Date) -> some View {
        let day = calendar.component(.day, from: date)
        let key = dateKey(date)
        let isSigned = signedDates.contains(key)

        return ZStack {
            if isSigned {
                // 已签到 - 圆圈 + 狗爪
                ZStack {
                    Circle()
                        .fill(Color.white)
                        .shadow(color: .black.opacity(0.05), radius: 1)
                    Image("paw_stamp")
                        .resizable()
                        .frame(width: 28, height: 28)
                }
                .frame(width: 34, height: 34)
            } else {
                // 统一深灰色数字
                Text("\(day)")
                    .font(.system(size: 15, weight: .regular))
                    .foregroundColor(.gray)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 38)
    }

    // MARK: - Generate days for month grid
    struct MonthDays {
        let startWeekday: Int  // 0=Sunday
        let dates: [Date]
    }

    private func generateDays() -> MonthDays {
        let components = calendar.dateComponents([.year, .month], from: currentMonth)
        guard let monthStart = calendar.date(from: components) else {
            return MonthDays(startWeekday: 0, dates: [])
        }
        let weekday = calendar.component(.weekday, from: monthStart) - 1  // 0=Sun

        let range = calendar.range(of: .day, in: .month, for: currentMonth)!
        var dates: [Date] = []
        for day in 1...range.count {
            if let d = calendar.date(byAdding: .day, value: day - 1, to: monthStart) {
                dates.append(d)
            }
        }

        return MonthDays(startWeekday: weekday, dates: dates)
    }

    private func monthYearString(from date: Date) -> String {
        let fmt = DateFormatter()
        fmt.dateFormat = "yyyy年M月"
        return fmt.string(from: date)
    }

    // MARK: - Milestone Card
    private var milestoneCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("签到里程碑")
                .font(.system(size: 16, weight: .bold))
                .foregroundColor(SignInViewStyle.textPrimary)

            ScrollViewReader { proxy in
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 16) {
                        ForEach(SignInMilestone.milestones, id: \.days) { milestone in
                            milestoneItem(milestone)
                                .id(milestone.days)
                        }
                    }
                    .padding(.horizontal, 2)
                }
                .onAppear {
                    scrollMilestonesToCurrentAnchor(proxy, animated: false)
                }
                .onChange(of: storage.user.claimedMilestoneDays) { _, _ in
                    scrollMilestonesToCurrentAnchor(proxy)
                }
            }
        }
        .padding(16)
        .background(SignInViewStyle.cardBackground)
        .cornerRadius(20)
        .shadow(color: .black.opacity(0.04), radius: 4, y: 2)
    }

    private func scrollMilestonesToCurrentAnchor(_ proxy: ScrollViewProxy, animated: Bool = true) {
        DispatchQueue.main.async {
            if animated {
                withAnimation(.easeOut(duration: 0.28)) {
                    proxy.scrollTo(milestoneScrollAnchorDays, anchor: .leading)
                }
            } else {
                proxy.scrollTo(milestoneScrollAnchorDays, anchor: .leading)
            }
        }
    }

    private func milestoneItem(_ milestone: SignInMilestone) -> some View {
        let isClaimed = storage.user.claimedMilestoneDays.contains(milestone.days)
        let isCompleted = storage.user.streakDays >= milestone.days
        let isCurrent = storage.user.streakDays == milestone.days - 1

        return VStack(spacing: 8) {
            // 礼物图标:已领取→已领取图标,可领取→彩色,未达标→灰度
            Image(isClaimed ? "gift_claimed_done" : (isCompleted ? "gift_claimed" : "gift_unclaimed"))
                .resizable()
                .frame(width: 52, height: 52)

            // 天数标签
            VStack(spacing: 2) {
                Text("连续签到")
                    .font(.system(size: 9))
                    .foregroundColor(isClaimed ? .gray : (isCompleted ? .green : (isCurrent ? .orange : SignInViewStyle.textSecondary)))
                Text("\(milestone.days)天")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(isClaimed ? .gray : (isCompleted ? .green : (isCurrent ? .orange : SignInViewStyle.textSecondary)))
            }

            // 金币奖励
            HStack(spacing: 2) {
                Image("emoji_coin")
                    .resizable()
                    .frame(width: 14, height: 14)
                Text("\(milestone.coinReward)")
                    .font(.system(size: 11))
                    .foregroundColor(.brown)
            }
        }
        .frame(width: 72)
    }

    // MARK: - Stats Card
    private var statsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("数据概览")
                .font(.system(size: 16, weight: .bold))
                .foregroundColor(SignInViewStyle.textPrimary)

            let stats = totalStats()

            HStack(spacing: 0) {
                statItem(title: "遛狗次数", value: "\(stats.count)", iconName: "WalkTrailIcon")
                Divider().frame(height: 36)
                statItem(title: "总距离", value: stats.distanceStr, iconName: "WalkDogDistanceLogo")
                Divider().frame(height: 36)
                statItem(title: "总时长", value: stats.durationStr, iconName: "WalkDogTimeLogo")
            }
        }
        .padding(16)
        .background(SignInViewStyle.cardBackground)
        .cornerRadius(20)
        .shadow(color: .black.opacity(0.04), radius: 4, y: 2)
    }

    private func statItem(title: String, value: String, iconName: String) -> some View {
        VStack(spacing: 4) {
            Image(iconName)
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(width: statIconSize(for: iconName), height: statIconSize(for: iconName))
            Text(value)
                .font(.system(size: 16, weight: .bold))
            Text(title)
                .font(.system(size: 11))
                .foregroundColor(SignInViewStyle.textSecondary)
        }
        .frame(maxWidth: .infinity)
    }
    
    private func statIconSize(for iconName: String) -> CGFloat {
        iconName == "WalkTrailIcon" ? 32 : 24
    }

    private func totalStats() -> (count: Int, distanceStr: String, durationStr: String) {
        let count = storage.user.totalWalks
        let totalDistance = storage.user.totalDistance
        let totalSeconds = storage.user.totalDuration
        let distanceStr = totalDistance >= 1000
            ? String(format: "%.1fkm", totalDistance / 1000)
            : "\(Int(totalDistance))m"

        let hours = Int(totalSeconds) / 3600
        let minutes = (Int(totalSeconds) % 3600) / 60
        let durationStr = hours > 0 ? "\(hours)h\(minutes)min" : "\(minutes)min"

        return (count, distanceStr, durationStr)
    }
    
    // MARK: - Weekly Challenges
    
    private var weeklyChallengesCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("周挑战")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(SignInViewStyle.textPrimary)
                Spacer()
                Text("每周一更新")
                    .font(.system(size: 12))
                    .foregroundColor(.secondary)
            }
            
            if storage.user.weeklyChallenges.isEmpty {
                Text("本周暂无挑战")
                    .font(.system(size: 14))
                    .foregroundColor(SignInViewStyle.textSecondary)
                    .padding(.vertical, 12)
            } else {
                ForEach(storage.user.weeklyChallenges) { challenge in
                    weeklyChallengeRow(challenge)
                }
            }
        }
        .padding(16)
        .background(SignInViewStyle.cardBackground)
        .cornerRadius(20)
        .shadow(color: .black.opacity(0.04), radius: 4, y: 2)
    }
    
    private func weeklyChallengeRow(_ challenge: WeeklyChallenge) -> some View {
        let needsAutoClaim = challenge.isCompleted && !challenge.isClaimed
        let progress = CGFloat(challenge.progress) / CGFloat(challenge.target)
        let barColor: Color = challenge.isClaimed || challenge.isCompleted ? .green : SignInViewStyle.pawColor
        
        return VStack(alignment: .leading, spacing: 10) {
            // 标题行
            HStack {
                Text(challenge.description)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(SignInViewStyle.textPrimary)
                Spacer()
                // 金币
                HStack(spacing: 3) {
                    Image("emoji_coin")
                        .resizable()
                        .frame(width: 15, height: 15)
                    Text("+\(challenge.coinReward)")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(Color(hex: "f5a623"))
                }
            }
            
            // 进度条
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 5)
                        .fill(Color.gray.opacity(0.12))
                        .frame(height: 10)
                    RoundedRectangle(cornerRadius: 5)
                        .fill(barColor)
                        .frame(width: max(10, geo.size.width * progress), height: 10)
                }
            }
            .frame(height: 10)
            
            // 底部操作行
            HStack {
                if challenge.isClaimed {
                    HStack(spacing: 4) {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 13))
                            .foregroundColor(.green)
                        Text("已自动领取")
                            .font(.system(size: 12))
                            .foregroundColor(.green)
                    }
                } else {
                    Text("\(challenge.progress)/\(challenge.target)")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(challenge.isCompleted ? .green : .secondary)
                }
                Spacer()
                if needsAutoClaim {
                    Text("自动领取中")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(.green)
                        .onAppear {
                            if storage.claimWeeklyChallenge(challenge.id) {
                                shopVM.refresh()
                            }
                        }
                }
            }
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 14)
                .fill(needsAutoClaim ? Color.green.opacity(0.06) : Color.clear)
                .overlay(
                    RoundedRectangle(cornerRadius: 14)
                        .stroke(needsAutoClaim ? Color.green.opacity(0.15) : Color.clear, lineWidth: 1)
                )
        )
    }
}
