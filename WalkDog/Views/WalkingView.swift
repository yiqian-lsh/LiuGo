import SwiftUI

struct WalkingView: View {
    @EnvironmentObject var walkVM: WalkViewModel
    @EnvironmentObject var dogVM: DogViewModel
    @Environment(\.dismiss) var dismiss
    @ObservedObject private var locationService = LocationService.shared
    private let storage = StorageService.shared

    @State private var showHomeAlert = false
    @State private var isLongPressing = false
    @State private var longPressProgress: CGFloat = 0
    @State private var longPressTimer: Timer?

    // 弹窗状态
    @State private var showTaskCompletePopup = false
    @State private var showWalkEndPopup = false
    @State private var popupTreatsEarned = 0
    @State private var popupTasksCompleted = 0
    @State private var popupBonusEarned = 0
    @State private var hasTriggeredTaskPopup = false // 确保任务完成弹窗只触发一次

    // 里程碑弹窗状态
    @State private var showMilestonePopup = false
    @State private var milestonePopupReward = 0
    @State private var milestonePopupDistance = ""
    @State private var notifiedMilestones: Set<Int> = [] // 已通知过的里程碑（避免重复弹窗）

    // 路线追踪
    @State private var showRouteTrail = false

    // 遛狗结束时记录的状态（用于弹窗显示）
    @State private var endWalkBonus = 0
    @State private var endWalkMilestoneRewards = 0
    @State private var endWalkCheckpoints: [LocationCheckpoint] = [] // 遛狗结束前保存的轨迹点
    @State private var endWalkDurationText = "00:00"
    @State private var endWalkDistanceText = "0 m"
    @State private var endWalkDistanceMeters: Double = 0
    @State private var endWalkIsCompleted = false
    @State private var endWalkDailyGoalTreatsEarned = 0
    @State private var endWalkDailyGoalTarget = 1
    @State private var endWalkDailyGoalPreviousProgress = 0
    @State private var endWalkDailyGoalCurrentProgress = 0
    @State private var endWalkWeeklyChallengeChanges: [WeeklyChallengeProgressChange] = []
    @State private var endWalkPreviousDailyTasks: [DailyTask] = []

    // 打字机文案相关
    @State private var currentText: String = ""
    @State private var displayedText: String = ""
    @State private var typewriterTask: Task<Void, Never>?
    @State private var textChangeTask: Task<Void, Never>?
    @State private var charIndex: Int = 0

    // 文案数组
    private let walkTexts = [
        "汪汪队，出发",
        "今天的快乐，是毛孩子给的",
        "这波不亏，我开心，你减肥",
        "报告主人，前方有草地！",
        "今天也是努力运动的乖狗狗",
        "铲屎官快走，我要当第一名",
        "风里有草香，还有我小小的快乐",
        "只要我走得够快，烦恼就追不上我",
        "遛狗进行中…",
        "出门散步，快乐加倍",
        "只要走得够快，肥肉就追不上我",
        "保持帅气，认真遛弯",
        "别拉我！这根草味道很特别",
        "每一步都踩在快乐上",
        "跟我走，带你看风景",
        "路过的地方，都是我的地盘",
        "勿扰，正在沉浸式遛弯",
        "走快点，别耽误我遛弯",
        "你怎么比我还走不动",
        "捡屎官今天表现一般",
        "别玩手机，看路！",
        "再不走，我就自己回家了",
        "你是不是又忘了带捡屎袋",
        "别老看路，看看路边的花啊",
        "走这么直干嘛，我要绕路探索",
        "你是不是故意走慢，想偷懒",
        "别总拉我回家，我还没玩够",
        "你腿那么长，怎么还没我走得快",
        "走这么规矩干嘛，小狗就要随便晃",
        "你遛我还是我遛你，搞搞清楚",
        "手机比我还好看是吧",
        "刚进入状态，你就想回家？",
        "走不动就说，我可以等你",
        "走累了？那换我遛你吧",
        "别怕别怕，我保护你",
        "前面的草地都快被别人闻完了",
        "散步不积极，思想有问题",
        "我闻我的，你走你的，互不干涉",
        "又忘捡屎袋了，我真的会谢",
        "我只是只小狗，别对我要求太高"
    ]

    private let bottomBarRatio: CGFloat = 0.17
    private let bottomBarCornerRadius: CGFloat = 60
    private let longPressDuration: Double = 1.0

    var body: some View {
        GeometryReader { geometry in
            let bottomBarHeight = geometry.size.height * bottomBarRatio
            let buttonDiameter = geometry.size.width / 3
            let buttonCenterY = geometry.size.height - bottomBarHeight
            let bottomButtonSize = bottomBarHeight * 0.29
            let isLocationStatusVisible = locationService.trackingState.isVisible

            ZStack(alignment: .bottom) {
                // 背景
                LinearGradient(
                    colors: [Color(hex: "d5ec26"), Color(hex: "d5ec26")],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .ignoresSafeArea()

                VStack(spacing: 0) {
                    topStatusRow
                        .padding(.top, 16)
                        .padding(.horizontal, 24)

                    if isLocationStatusVisible {
                        locationStatusBanner
                            .padding(.horizontal, 24)
                            .padding(.top, 10)
                            .transition(.move(edge: .top).combined(with: .opacity))
                    }

                    // 进度条
                    milestoneProgressBar
                        .padding(.top, isLocationStatusVisible ? 10 : 16)
                        .padding(.horizontal, 24)

                    // 标语（打字机效果）
                    Text(displayedText)
                        .dymonFont(size: 24)
                        .foregroundColor(Color(hex: "414625"))
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                        .padding(.horizontal, 24)
                        .padding(.top, isLocationStatusVisible ? 24 : 48)

                    Spacer(minLength: 0)
                }

                // 狗狗动画固定在页面主体区域，定位提示出现时不跟随上方内容下移
                dogVisual
                    .frame(width: geometry.size.width, height: 450)
                    .position(
                        x: geometry.size.width / 2,
                        y: dogCenterY(for: geometry.size.height, locationStatusVisible: isLocationStatusVisible)
                    )



                // 底部栏
                bottomBar(h: bottomBarHeight, buttonSize: bottomButtonSize)

                // End 按钮 - 水平居中，中心对齐底部栏顶部
                ZStack {
                    // 长按进度环
                    Circle()
                        .stroke(Color(hex: "414625").opacity(0.15), lineWidth: 4)
                        .frame(width: buttonDiameter + 12, height: buttonDiameter + 12)

                    Circle()
                        .trim(from: 0, to: longPressProgress)
                        .stroke(Color(hex: "414625"), style: StrokeStyle(lineWidth: 4, lineCap: .round))
                        .frame(width: buttonDiameter + 12, height: buttonDiameter + 12)
                        .rotationEffect(.degrees(-90))
                        .opacity(isLongPressing ? 1 : 0)

                    // 按钮图片
                    Image("WalkDogEndButton")
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: buttonDiameter, height: buttonDiameter)
                        .scaleEffect(isLongPressing ? 0.9 : 1.0)
                        .animation(.easeInOut(duration: 0.15), value: isLongPressing)
                }
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { _ in
                            if !isLongPressing {
                                startLongPress()
                            }
                        }
                        .onEnded { _ in
                            cancelLongPress()
                        }
                )
                .position(
                    x: geometry.size.width / 2,
                    y: buttonCenterY
                )

                            Text(isLongPressing ? "松开即结束" : "长按结束遛狗")
                    .dymonFont(size: 24)
                    .foregroundColor(Color(hex: "666666").opacity(isLongPressing ? 0.5 : 0.2))
                    .animation(.easeInOut(duration: 0.2), value: isLongPressing)
                    .position(
                        x: geometry.size.width / 2,
                        y: buttonCenterY - buttonDiameter / 2 - 20
                    )

                            // 弹窗层
                if showTaskCompletePopup {
                    taskCompletePopup
                }
                if showWalkEndPopup {
                    walkEndSummaryPopup
                }
                if showMilestonePopup {
                    milestoneCollectedPopup
                }
            }
        }
        .ignoresSafeArea(.container, edges: .bottom)
        .onReceive(walkVM.$distance) { _ in
            checkTaskCompletion()
            checkMilestoneReached()
        }
        .onAppear {
            // 初始文案从前10条中随机选择
            let firstTen = Array(walkTexts.prefix(10))
            currentText = firstTen.randomElement() ?? walkTexts[0]
            startTypewriterTimer()
        }
        .onDisappear {
            stopTypewriterTimer()
        }
        .onChange(of: showWalkEndPopup) { _, newValue in
            if !newValue {
                dismiss()
            }
        }
        .sheet(isPresented: $showRouteTrail) {
            RouteTrailView()
                .environmentObject(walkVM)
        }
    }

    // MARK: - Typewriter Animation

    private func startTypewriterTimer() {
        // 每120秒更换文案
        textChangeTask = Task {
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 120_000_000_000)
                await MainActor.run { pickNewRandomText() }
            }
        }

        // 开始打字动画
        startTypewriterAnimation()
    }

    private func stopTypewriterTimer() {
        typewriterTask?.cancel()
        typewriterTask = nil
        textChangeTask?.cancel()
        textChangeTask = nil
    }

    private func pickNewRandomText() {
        // 停止当前打字动画
        typewriterTask?.cancel()
        charIndex = 0
        displayedText = ""

        // 随机选一条文案（避免和当前相同）
        var newText = walkTexts.randomElement() ?? walkTexts[0]
        while newText == currentText && walkTexts.count > 1 {
            newText = walkTexts.randomElement() ?? walkTexts[0]
        }
        currentText = newText

        // 开始打字动画
        startTypewriterAnimation()
    }

    private func startTypewriterAnimation() {
        charIndex = 0
        displayedText = ""

        typewriterTask = Task { [self] in
            let text = self.currentText
            while self.charIndex < text.count && !Task.isCancelled {
                let index = text.index(text.startIndex, offsetBy: self.charIndex)
                await MainActor.run {
                    self.displayedText.append(text[index])
                    self.charIndex += 1
                }
                try? await Task.sleep(nanoseconds: 100_000_000) // 0.1秒
            }
        }
    }

    // MARK: - Milestone Check

    private func checkMilestoneReached() {
        // 只更新里程碑状态，不显示弹窗
        for milestone in walkVM.milestones {
            if milestone.isReached && !milestone.isClaimed && !notifiedMilestones.contains(milestone.id) {
                notifiedMilestones.insert(milestone.id)
            }
        }
    }

    // MARK: - Task Completion Check (已禁用)

    private func checkTaskCompletion() {
        // 已禁用5个零食奖励逻辑
    }

    // MARK: - Long Press Helpers

    private func startLongPress() {
        isLongPressing = true
        longPressProgress = 0

        // 进度条动画
        withAnimation(.linear(duration: longPressDuration)) {
            longPressProgress = 1.0
        }

        // 2秒后结束遛狗并显示总结弹窗
        longPressTimer = Timer.scheduledTimer(withTimeInterval: longPressDuration, repeats: false) { [self] _ in
            longPressTimer?.invalidate()
            longPressTimer = nil
            HapticManager.shared.medium()

            finishWalkWithSummary(allowIncomplete: true)
        }
    }

    @discardableResult
    private func finishWalkWithSummary(allowIncomplete: Bool) -> Bool {
        guard walkVM.isWalking else { return false }

        // 先冻结本次结算数据（endWalkWithoutDismiss 会清掉 currentSession）
        let endSession = walkVM.createEndSession()
        guard allowIncomplete || endSession.isTaskCompleted else { return false }

        let completedWalksBefore = StorageService.shared.todayCompletedWalkCount()
        let dailyGoalTarget = max(1, StorageService.shared.user.dailyTaskGoal)
        endWalkCheckpoints = endSession.checkpoints
        endWalkDurationText = endSession.durationString
        endWalkDistanceText = endSession.distanceString
        endWalkDistanceMeters = endSession.distance
        endWalkIsCompleted = endSession.isTaskCompleted
        endWalkDailyGoalTarget = dailyGoalTarget
        endWalkDailyGoalPreviousProgress = min(completedWalksBefore, dailyGoalTarget)
        endWalkDailyGoalCurrentProgress = min(completedWalksBefore + (endSession.isTaskCompleted ? 1 : 0), dailyGoalTarget)
        endWalkPreviousDailyTasks = StorageService.shared.user.dailyTasks

        // 结算（计算实际奖励并存入 settled* 属性）
        walkVM.endWalkWithoutDismiss()

        // 从结算结果读取（确保页面显示值与实际发放值一致）
        endWalkMilestoneRewards = walkVM.settledTotalMilestoneRewards
        endWalkDailyGoalTreatsEarned = walkVM.settledDailyGoalTreatsEarned
        endWalkWeeklyChallengeChanges = walkVM.settledWeeklyChallengeChanges
        endWalkBonus = 0
        showWalkEndPopup = true
        return true
    }

    private func calculateTreats() -> Int {
        return 0 // 零食奖励已改为仅里程碑奖励
    }

    private func calculateCoins() -> Int {
        return StorageService.shared.user.coins // 便便金币（需要根据实际获得的数量来计算，这里用当前余额做示例）
    }

    private func cancelLongPress() {
        isLongPressing = false
        longPressProgress = 0
        longPressTimer?.invalidate()
        longPressTimer = nil
    }

    // MARK: - Popup Views

    private var taskCompletePopup: some View {
        RewardPopupView(
            icon: "🎉",
            title: "任务完成！",
            message: "获得 \(popupTreatsEarned) 个零食",
            iconSize: 60,
            titleSize: 22,
            messageSize: 16,
            onDismiss: { showTaskCompletePopup = false }
        )
    }

    private var milestoneCollectedPopup: some View {
        RewardPopupView(
            icon: "🦴",
            title: "里程碑达成！",
            message: "走了 \(milestonePopupDistance)，获得 \(milestonePopupReward) 个零食",
            iconSize: 60,
            titleSize: 22,
            messageSize: 16,
            onDismiss: { showMilestonePopup = false }
        )
    }

    private var walkEndSummaryPopup: some View {
        let distanceInKm = endWalkDistanceMeters / 1000.0
        // 可乐消耗：1km ≈ 50大卡，1罐可乐 ≈ 140大卡，所以 1km ≈ 0.4罐
        let caloriesBurned = distanceInKm * 0.4
        // 狗狗步数：根据段位计算
        let stepsPerKm: Int
        switch dogVM.dog.rank {
        case .large, .unique:
            stepsPerKm = 2000
        case .medium:
            stepsPerKm = 2500
        case .small:
            stepsPerKm = 3000
        }
        let dogSteps = Int(distanceInKm * Double(stepsPerKm))
        let rewardsEarned = endWalkMilestoneRewards + endWalkBonus + endWalkDailyGoalTreatsEarned

        let isCompleted = endWalkIsCompleted

        return WalkEndPopupView(
            isCompleted: isCompleted,
            checkpoints: endWalkCheckpoints,
            duration: endWalkDurationText,
            distance: endWalkDistanceText,
            caloriesBurned: caloriesBurned,
            dogSteps: dogSteps,
            rewardsEarned: rewardsEarned,
            dailyGoalTreatsEarned: endWalkDailyGoalTreatsEarned,
            dailyGoalTarget: endWalkDailyGoalTarget,
            dailyGoalPreviousProgress: endWalkDailyGoalPreviousProgress,
            dailyGoalCurrentProgress: endWalkDailyGoalCurrentProgress,
            weeklyChallengeChanges: endWalkWeeklyChallengeChanges,
            dailyTasks: StorageService.shared.user.dailyTasks,
            previousDailyTasks: endWalkPreviousDailyTasks,
            onDismiss: {
                showWalkEndPopup = false
            }
        )
        .transition(.scale.combined(with: .opacity))
    }

    // MARK: - Top Status Row

    private var locationStatusBanner: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: locationService.trackingState.canOpenSettings ? "location.slash.fill" : "location.fill")
                .font(.system(size: 15, weight: .semibold))
                .foregroundColor(Color(hex: "414625"))
                .padding(.top, 2)

            VStack(alignment: .leading, spacing: 3) {
                Text(locationService.trackingState.title)
                    .dymonFont(size: 14, weight: .bold)
                    .foregroundColor(Color(hex: "414625"))
                Text(locationService.trackingState.message)
                    .font(.system(size: 11))
                    .foregroundColor(Color(hex: "414625").opacity(0.72))
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 8)

            if locationService.trackingState.canOpenSettings {
                Button {
                    openAppSettings()
                } label: {
                    Text("去设置")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(Color(hex: "414625"))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Color.white.opacity(0.65))
                        .cornerRadius(10)
                }
            }
        }
        .padding(12)
        .background(Color.white.opacity(0.45))
        .cornerRadius(14)
        .overlay(
            RoundedRectangle(cornerRadius: 14)
                .stroke(Color.white.opacity(0.55), lineWidth: 1)
        )
        .animation(.easeInOut(duration: 0.2), value: locationService.trackingState)
    }

    private func openAppSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(url)
    }

    private var topStatusRow: some View {
        HStack {
            HStack(spacing: 8) {
                Image("WalkDogTimeLogo")
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 36, height: 36)

                Text(walkVM.durationString)
                    .dymonFont(size: 24, weight: .bold)
                    .foregroundColor(Color(hex: "1a1a1a"))
            }

            Spacer()

            // 距离图标 = 可点击查看路线
            Button(action: {
                showRouteTrail = true
                HapticManager.shared.light()
            }) {
                HStack(spacing: 8) {
                    Image("WalkDogDistanceLogo")
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 36, height: 36)

                    Text(walkVM.distanceString)
                        .dymonFont(size: 24, weight: .bold)
                        .foregroundColor(Color(hex: "1a1a1a"))
                }
            }
        }
    }

    // MARK: - Milestone Progress Bar

    private var milestoneProgressBar: some View {
        VStack(spacing: 8) {
            // 进度条背景
            GeometryReader { geometry in
                let barHeight: CGFloat = 16
                let borderWidth: CGFloat = 4 // 白色描边宽度
                let progressMax = walkVM.getProgressBarMaxDistance()
                let progress = min(walkVM.distance / progressMax, 1.0)
                let horizontalPadding: CGFloat = 35 // 每边减少35pt
                let availableWidth = geometry.size.width - horizontalPadding * 2
                let totalBarWidth = availableWidth + borderWidth * 2
                let barStartX = (geometry.size.width - totalBarWidth) / 2 // 居中起始X
                let positions = walkVM.getNodePositions()

                ZStack(alignment: .leading) {
                    // 白色描边
                    RoundedRectangle(cornerRadius: (barHeight + borderWidth * 2) / 2)
                        .fill(Color.white)
                        .frame(width: totalBarWidth, height: barHeight + borderWidth * 2)
                        .shadow(color: .black.opacity(0.15), radius: 4, y: 2)
                        .offset(x: barStartX)

                    // 灰色背景
                    RoundedRectangle(cornerRadius: barHeight / 2)
                        .fill(Color.gray.opacity(0.3))
                        .frame(width: availableWidth, height: barHeight)
                        .offset(x: barStartX + borderWidth)

                    // 进度填充
                    RoundedRectangle(cornerRadius: barHeight / 2)
                        .fill(
                            LinearGradient(
                                colors: [Color(hex: "f7d63b"), Color(hex: "f7b63b")],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(width: availableWidth * progress, height: barHeight)
                        .offset(x: barStartX + borderWidth)

                    // 里程碑节点（不使用HStack，手动定位每个节点）
                    ForEach(walkVM.milestones) { milestone in
                        let index = milestone.id - 1
                        let position = positions[index]
                        milestoneNode(milestone: milestone, position: position)
                            .position(x: barStartX + borderWidth + availableWidth * position, y: 22)
                    }
                }
            }
            .frame(height: 44)

            // 里程碑标签（与节点对齐）
            GeometryReader { geometry in
                let horizontalPadding: CGFloat = 35
                let availableWidth = geometry.size.width - horizontalPadding * 2
                let totalBarWidth = availableWidth + 8
                let barStartX = (geometry.size.width - totalBarWidth) / 2
                let positions = walkVM.getNodePositions()

                ZStack {
                    ForEach(walkVM.milestones) { milestone in
                        let index = milestone.id - 1
                        let position = positions[index]
                        let visualDist = walkVM.getVisualDistance(for: milestone.id)
                        Text(visualDist >= 1000 ?
                             String(format: "%.0fkm", visualDist / 1000) :
                             String(format: "%.0fm", visualDist))
                            .dymonFont(size: 12)
                            .foregroundColor(milestone.isReached ? Color(hex: "1a1a1a") : Color(hex: "999999"))
                            .position(x: barStartX + 4 + availableWidth * position, y: 6)
                    }
                }
                .frame(width: geometry.size.width, height: 12)
            }
            .frame(height: 12)
        }
    }

    private func milestoneNode(milestone: WalkMilestone, position: CGFloat) -> some View {
        Button(action: {
            if milestone.isReached && !milestone.isClaimed {
                AudioManager.shared.play("collect-points")
                HapticManager.shared.success()
                let reward = walkVM.claimMilestone(id: milestone.id)
                milestonePopupReward = reward
                milestonePopupDistance = milestone.displayDistance
                showMilestonePopup = true
            }
        }) {
            milestoneImage(for: milestone)
                .frame(width: 44, height: 44)
        }
        .disabled(!milestone.isReached || milestone.isClaimed)
    }

    private func milestoneImage(for milestone: WalkMilestone) -> some View {
        let imageName: String
        if milestone.isClaimed {
            imageName = "MilestoneClaimed"
        } else if milestone.isReached {
            imageName = "MilestoneReached"
        } else {
            imageName = "MilestoneUnreached"
        }

        return Image(imageName)
            .resizable()
            .aspectRatio(contentMode: .fit)
    }

    // MARK: - Dog Visual

    private var dogVisual: some View {
        VStack(spacing: 10) {
            WalkingGIFView(gifName: currentDogGifName)
                .frame(height: 450)
        }
        .offset(y: -20)
    }

    private func dogCenterY(for screenHeight: CGFloat, locationStatusVisible: Bool) -> CGFloat {
        screenHeight * 0.49 + (locationStatusVisible ? 48 : 0)
    }

    /// 根据当前装备的装扮选择遛狗页狗狗动画
    private var currentDogGifName: String {
        // 查找已装备的装扮
        guard let outfit = ShopItem.outfits.first(where: { storage.isItemEquipped($0.id) }),
              !outfit.outfitImageName.isEmpty else {
            return "WalkDogDog"
        }
        // 使用装备素材名（outfit_xxx）作为 gif 文件名
        return outfit.outfitImageName
    }

// MARK: - Animated GIF View
private struct WalkingGIFView: UIViewRepresentable {
    let gifName: String

    func makeUIView(context: Context) -> UIGIFImageView {
        let imageView = UIGIFImageView(frame: .zero)
        imageView.contentMode = .scaleAspectFit
        imageView.clipsToBounds = true
        imageView.loadGIF(named: gifName)
        return imageView
    }

    func updateUIView(_ uiView: UIGIFImageView, context: Context) {
        if uiView.animationImages == nil || uiView.animationImages?.isEmpty == true {
            uiView.loadGIF(named: gifName)
        }
    }
}

// MARK: - Custom UIImageView for GIF with size constraint
class UIGIFImageView: UIImageView {
    private let maxHeight: CGFloat = 380

    override init(frame: CGRect) {
        super.init(frame: frame)
        setup()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setup()
    }

    private func setup() {
        contentMode = .scaleAspectFit
        clipsToBounds = true
    }

    override var intrinsicContentSize: CGSize {
        guard let firstImage = animationImages?.first ?? image else {
            return CGSize(width: UIView.noIntrinsicMetric, height: maxHeight)
        }
        let aspectRatio = firstImage.size.width / firstImage.size.height
        let height = min(maxHeight, bounds.height > 0 ? bounds.height : maxHeight)
        let width = height * aspectRatio
        return CGSize(width: width, height: height)
    }

    func loadGIF(named: String) {
        guard let url = Bundle.main.url(forResource: named, withExtension: "gif"),
              let source = CGImageSourceCreateWithURL(url as CFURL, nil) else {
            #if DEBUG
            print("Failed to load GIF: \(named)")
            #endif
            return
        }

        let frameCount = CGImageSourceGetCount(source)
        guard frameCount > 0 else { return }

        var images: [UIImage] = []
        var totalDuration: Double = 0

        for i in 0..<frameCount {
            guard let cgImage = CGImageSourceCreateImageAtIndex(source, i, nil) else { continue }
            images.append(UIImage(cgImage: cgImage))

            var duration = 0.1
            if let properties = CGImageSourceCopyPropertiesAtIndex(source, i, nil) as? [String: Any],
               let gifProperties = properties[kCGImagePropertyGIFDictionary as String] as? [String: Any] {
                if let unclampedDelay = gifProperties[kCGImagePropertyGIFUnclampedDelayTime as String] as? Double, unclampedDelay > 0 {
                    duration = unclampedDelay
                } else if let delayTime = gifProperties[kCGImagePropertyGIFDelayTime as String] as? Double, delayTime > 0 {
                    duration = delayTime
                }
            }
            totalDuration += duration
        }

        if !images.isEmpty {
            animationImages = images
            animationDuration = totalDuration
            animationRepeatCount = 0
            startAnimating()
        }
    }
}

    // MARK: - Poop Coin Button



    // MARK: - Bottom Bar

    private func bottomBar(h: CGFloat, buttonSize: CGFloat) -> some View {
        HStack {
            Button(action: {
                HapticManager.shared.light()
                showHomeAlert = true
            }) {
                Image("WalkDogHomeButton")
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: buttonSize, height: buttonSize)
            }

            Spacer()

            Button(action: {
                HapticManager.shared.light()
                showHomeAlert = true
            }) {
                Image("WalkDogExitButton")
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: buttonSize, height: buttonSize)
            }
        }
        .padding(.horizontal, 30).padding(.top, -20)
        .frame(height: h, alignment: .center)
        .frame(maxWidth: .infinity)
        .background(
            BottomBarShape(cornerRadius: bottomBarCornerRadius)
                .fill(Color(hex: "e5f56b"))
        )
        .alert("返回主页", isPresented: $showHomeAlert) {
            Button("确定", role: .destructive) {
                HapticManager.shared.medium()
                if !finishWalkWithSummary(allowIncomplete: false) {
                    walkVM.endWalk()
                    dismiss()
                }
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("确定要结束当前遛狗吗？")
        }
    }
}

struct WalkingView_Previews: PreviewProvider {
    static var previews: some View {
        WalkingView()
            .environmentObject(WalkViewModel())
            .environmentObject(DogViewModel())
    }
}

// MARK: - 通用奖励弹窗（点击任意位置关闭）
struct RewardPopupView: View {
    let icon: String
    let title: String
    let message: String
    var iconSize: CGFloat = 60
    var titleSize: CGFloat = 22
    var messageSize: CGFloat = 16
    var onDismiss: (() -> Void)? = nil

    var body: some View {
        ZStack {
            // 全屏透明背景，点击关闭
            Color.clear
                .contentShape(Rectangle())
                .onTapGesture {
                    onDismiss?()
                }

            // 弹窗内容
            VStack(spacing: 16) {
                Text(icon)
                    .font(.system(size: iconSize))

                Text(title)
                    .dymonFont(size: titleSize, weight: .bold)
                    .foregroundColor(Color(hex: "1a1a1a"))

                Text(message)
                    .dymonFont(size: messageSize)
                    .foregroundColor(Color(hex: "666666"))
            }
            .padding(32)
            .background(
                RoundedRectangle(cornerRadius: 24)
                    .fill(Color.white.opacity(0.95))
                    .shadow(color: .black.opacity(0.15), radius: 20, x: 0, y: 10)
            )
        }
        .transition(.scale.combined(with: .opacity))
    }
}

// MARK: - 遛狗结束结算页
struct WalkEndPopupView: View {
    /// 是否完成（时长>5min且距离>500m）
    let isCompleted: Bool
    /// 本次遛狗的GPS轨迹点
    let checkpoints: [LocationCheckpoint]
    let duration: String
    let distance: String
    let caloriesBurned: Double
    let dogSteps: Int
    let rewardsEarned: Int
    let dailyGoalTreatsEarned: Int
    let dailyGoalTarget: Int
    let dailyGoalPreviousProgress: Int
    let dailyGoalCurrentProgress: Int
    let weeklyChallengeChanges: [WeeklyChallengeProgressChange]
    let dailyTasks: [DailyTask]
    let previousDailyTasks: [DailyTask]
    let onDismiss: () -> Void

    @State private var currentPage = 0
    @State private var animateWeeklyProgress = false
    @State private var showWeeklyAutoClaimStatus = false
    @State private var animatedCompletedTaskIDs: Set<String> = []
    @State private var animatedRewardsCount: Int = 0
    @State private var routeAnimationProgress: CGFloat = 0
    private let routeAnimationDuration: Double = 2.0
    private var pageCount: Int { isCompleted ? 3 : 1 }

    // 庆祝彩带（从顶部飘落）
    @State private var confetti: [(id: Int, x: CGFloat, y: CGFloat, rotation: Double, color: Color, size: CGSize, delay: Double)] = []

    var body: some View {
        ZStack {
            Color(hex: "d5ec26")
                .ignoresSafeArea()

            Color.white.opacity(0.22)
                .clipShape(Circle())
                .frame(width: 260, height: 260)
                .offset(x: 120, y: -310)
                .ignoresSafeArea()

            Color(hex: "414625").opacity(0.06)
                .clipShape(Circle())
                .frame(width: 220, height: 220)
                .offset(x: -150, y: 270)
                .ignoresSafeArea()

            // 庆祝动画（仅在完成时显示）
            if isCompleted {
                // 彩带飘落（先渲染，在底层）
                ForEach(Array(confetti.enumerated()), id: \.offset) { _, c in
                    RoundedRectangle(cornerRadius: 2)
                        .fill(c.color)
                        .frame(width: c.size.width, height: c.size.height)
                        .rotationEffect(.degrees(c.rotation))
                        .position(x: c.x, y: c.y)
                }
            }

            VStack(spacing: 0) {
                header

                TabView(selection: $currentPage) {
                    routeSummaryPage
                        .tag(0)
                    if isCompleted {
                        dailyTasksPage
                            .tag(1)
                        weeklyChallengesPage
                            .tag(2)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
                .animation(.spring(response: 0.34, dampingFraction: 0.86), value: currentPage)

                bottomAction
            }
            .padding(.top, 12)
        }
        .onAppear {
            withAnimation(.linear(duration: routeAnimationDuration)) {
                routeAnimationProgress = 1.0
            }
            startRewardsAnimation()
            if isCompleted {
                HapticManager.shared.celebration()
                startCelebrationEffects()
            }
        }
        .onChange(of: currentPage) { _, page in
            HapticManager.shared.light()
            if page == 1 {
                startDailyTaskCompletionAnimation()
            }
            if page == 2 {
                withAnimation(.easeOut(duration: 0.8).delay(0.15)) {
                    animateWeeklyProgress = true
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.75)) {
                        showWeeklyAutoClaimStatus = true
                    }
                }
            }
        }
    }

    private var header: some View {
        HStack {
            Text(isCompleted ? "本次遛狗完成！" : "本次遛狗未达标")
                .dymonFont(size: 28, weight: .bold)
                .foregroundColor(Color(hex: "28312D"))
                .lineLimit(1)
                .minimumScaleFactor(0.82)
            Spacer()
            Image("DogHead")
                .resizable()
                .frame(width: 46, height: 46)
                .background(Color.white)
                .clipShape(Circle())
                .shadow(color: Color(hex: "414625").opacity(0.14), radius: 8, y: 3)
        }
        .padding(.horizontal, 22)
        .padding(.bottom, 4)
    }

    private var routeSummaryPage: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 16) {
                WalkEndRoutePreview(
                    checkpoints: checkpoints,
                    progress: routeAnimationProgress
                )
                .frame(height: 230)

                summarySection

                if isCompleted {
                    rewardHero
                } else {
                    unmetGoalNotice
                }
            }
            .padding(.horizontal, 22)
            .padding(.top, 10)
            .padding(.bottom, 12)
        }
    }

    private var dailyTasksPage: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 16) {
                pageTitle(
                    title: "每日任务",
                    subtitle: isCompleted ? "本次遛狗带来的任务进度已经更新" : "本次未达标，任务进度没有变化"
                )

                if dailyTasks.isEmpty {
                    emptyState(text: "今天暂无每日任务")
                } else {
                    VStack(spacing: 8) {
                        ForEach(Array(dailyTasks.enumerated()), id: \.element.id) { index, task in
                            dailyTaskRow(task)
                            if index < dailyTasks.count - 1 {
                                dividerLine
                                    .padding(.leading, 30)
                            }
                        }
                    }
                    .contentCard()
                }
            }
            .padding(.horizontal, 22)
            .padding(.top, 18)
            .padding(.bottom, 12)
        }
    }

    private var weeklyChallengesPage: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 16) {
                pageTitle(
                    title: "周挑战",
                    subtitle: weeklyChallengeChanges.isEmpty ? "本次暂无周挑战进度变化" : "进度达到 100% 后会自动领取奖励"
                )

                if weeklyChallengeChanges.isEmpty {
                    emptyState(text: "本次暂无周挑战进度变化")
                } else {
                    VStack(spacing: 18) {
                        ForEach(weeklyChallengeChanges) { change in
                            weeklyChallengeProgressRow(change)
                        }
                    }
                    .contentCard()
                }
            }
            .padding(.horizontal, 22)
            .padding(.top, 18)
            .padding(.bottom, 12)
        }
    }

    private var bottomAction: some View {
        VStack(spacing: 10) {
            Button {
                if currentPage < pageCount - 1 {
                    withAnimation(.spring(response: 0.34, dampingFraction: 0.86)) {
                        currentPage += 1
                    }
                } else {
                    onDismiss()
                }
            } label: {
                Text("继续")
                    .dymonFont(size: 20, weight: .bold)
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(
                        LinearGradient(
                            colors: [Color(hex: "414625"), Color(hex: "2F3520")],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .shadow(color: Color(hex: "414625").opacity(0.25), radius: 8, y: 4)
            }

            if pageCount > 1 {
                pageDots
            }
        }
        .padding(.horizontal, 22)
        .padding(.top, 12)
        .padding(.bottom, 24)
        .background(Color(hex: "d5ec26").opacity(0.96))
    }

    private var pageDots: some View {
        HStack(spacing: 7) {
            ForEach(0..<pageCount, id: \.self) { index in
                Circle()
                    .fill(index == currentPage ? Color(hex: "414625") : Color.white.opacity(0.65))
                    .frame(width: index == currentPage ? 9 : 7, height: index == currentPage ? 9 : 7)
                    .overlay(
                        Circle()
                            .stroke(Color(hex: "414625").opacity(index == currentPage ? 0 : 0.18), lineWidth: 1)
                    )
                    .animation(.spring(response: 0.24, dampingFraction: 0.8), value: currentPage)
            }
        }
        .frame(height: 12)
    }

    private func pageTitle(title: String, subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .dymonFont(size: 26, weight: .bold)
                .foregroundColor(Color(hex: "28312D"))
            Text(subtitle)
                .font(.system(size: 14, weight: .medium))
                .foregroundColor(Color(hex: "414625").opacity(0.65))
        }
    }

    private func emptyState(text: String) -> some View {
        VStack(spacing: 12) {
            Image("DogHead")
                .resizable()
                .frame(width: 52, height: 52)
                .opacity(0.65)
            Text(text)
                .dymonFont(size: 16, weight: .bold)
                .foregroundColor(Color(hex: "414625").opacity(0.65))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 44)
        .contentCard()
    }

    private var rewardHero: some View {
        HStack(spacing: 14) {
            Image("emoji_treat")
                .resizable()
                .frame(width: 44, height: 44)
                .padding(10)
                .background(Color.white.opacity(0.75))
                .clipShape(Circle())

            VStack(alignment: .leading, spacing: 3) {
                Text("本次获得奖励")
                    .dymonFont(size: 16, weight: .bold)
                    .foregroundColor(Color(hex: "414625"))
                Text("\(animatedRewardsCount) 个零食")
                    .dymonFont(size: 30, weight: .bold)
                    .foregroundColor(Color(hex: "28312D"))
                if dailyGoalTreatsEarned > 0 {
                    Text("含强度目标额外奖励 +\(dailyGoalTreatsEarned)")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(Color(hex: "f5a623"))
                }
            }
            Spacer()
        }
        .padding(16)
        .background(Color.white.opacity(0.72))
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
    }

    private var unmetGoalNotice: some View {
        HStack(spacing: 14) {
            Image("DogHead")
                .resizable()
                .frame(width: 44, height: 44)
                .opacity(0.8)

            VStack(alignment: .leading, spacing: 4) {
                Text("这次还差一点")
                    .dymonFont(size: 18, weight: .bold)
                    .foregroundColor(Color(hex: "414625"))
                Text("本次未达标，不结算每日任务和周挑战。")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(Color(hex: "414625").opacity(0.66))
            }
            Spacer()
        }
        .padding(16)
        .background(Color.white.opacity(0.72))
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
    }

    // MARK: - 庆祝动画
    private func startCelebrationEffects() {
        let screenW = UIScreen.main.bounds.width
        let screenH = UIScreen.main.bounds.height
        let confettiColors: [Color] = [
            Color(hex: "FFD700"), Color(hex: "f5a623"),
            Color(hex: "d5ec26"), .white,
            Color.pink.opacity(0.7), Color.orange.opacity(0.7),
            Color(hex: "f7d63b")
        ]
        var newConfetti: [(id: Int, x: CGFloat, y: CGFloat, rotation: Double, color: Color, size: CGSize, delay: Double)] = []
        for i in 0..<40 {
            let startX = CGFloat.random(in: -20...(screenW + 20))
            let startY = CGFloat.random(in: -120...(-10))
            let size = CGSize(width: CGFloat.random(in: 4...9), height: CGFloat.random(in: 10...22))
            newConfetti.append((
                id: i,
                x: startX, y: startY,
                rotation: 0,
                color: confettiColors.randomElement()!,
                size: size,
                delay: Double.random(in: 0...1.0)
            ))
        }
        confetti = newConfetti

        for i in 0..<40 {
            let endY = screenH + CGFloat.random(in: 30...100)
            let rotation = Double.random(in: -720...720)
            let duration = Double.random(in: 2.5...4.5)
            DispatchQueue.main.asyncAfter(deadline: .now() + newConfetti[i].delay) {
                withAnimation(.easeIn(duration: duration)) {
                    confetti[i].y = endY
                    confetti[i].rotation = rotation
                }
            }
        }
    }

    private var summarySection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("本次数据")
                .dymonFont(size: 18, weight: .bold)
                .foregroundColor(Color(hex: "333333"))

            VStack(spacing: 0) {
                summaryRow(text: "时长", value: duration, textSize: 16, valueSize: 16)
                dividerLine
                summaryRow(text: "里程", value: distance, textSize: 16, valueSize: 16)
                dividerLine
                summaryRow(text: "狗狗步数", value: "\(dogSteps) 步", textSize: 16, valueSize: 16)
            }
        }
        .contentCard()
    }

    // MARK: - 奖励行
    private var rewardsRow: some View {
        HStack {
            Text("本次获得奖励")
                .dymonFont(size: 16)
                .foregroundColor(Color(hex: "333333"))
            Spacer()
            HStack(spacing: 4) {
                Image("emoji_treat")
                    .resizable()
                    .frame(width: 16, height: 16)
                Text("\(animatedRewardsCount)")
                    .dymonFont(size: 16, weight: .bold)
                    .foregroundColor(Color(hex: "1a1a1a"))
                    .contentTransition(.numericText())
                Text("个")
                    .dymonFont(size: 16)
                    .foregroundColor(Color(hex: "333333"))
            }
        }
        .padding(.vertical, 8)
    }

    private var dailyGoalRewardRow: some View {
        HStack {
            VStack(alignment: .leading, spacing: 3) {
                Text("强度目标额外奖励")
                    .dymonFont(size: 16)
                    .foregroundColor(Color(hex: "333333"))
                Text("今日遛狗 \(dailyGoalCurrentProgress)/\(dailyGoalTarget)")
                    .dymonFont(size: 11)
                    .foregroundColor(Color(hex: "666666"))
            }
            Spacer()
            HStack(spacing: 4) {
                Image("emoji_treat")
                    .resizable()
                    .frame(width: 16, height: 16)
                Text("+\(dailyGoalTreatsEarned)")
                    .dymonFont(size: 16, weight: .bold)
                    .foregroundColor(Color(hex: "f5a623"))
                Text("个")
                    .dymonFont(size: 16)
                    .foregroundColor(Color(hex: "333333"))
            }
        }
        .padding(.vertical, 8)
    }

    private func startRewardsAnimation() {
        let animateDuration: Double = 2.0
        let steps = rewardsEarned
        let stepDuration = animateDuration / Double(max(steps, 1))
        for i in 0...steps {
            DispatchQueue.main.asyncAfter(deadline: .now() + stepDuration * Double(i) + 0.3) {
                withAnimation(.linear(duration: stepDuration)) {
                    animatedRewardsCount = i
                }
            }
        }
    }

    private func weeklyChallengeProgressRow(_ change: WeeklyChallengeProgressChange) -> some View {
        let shownProgress = animateWeeklyProgress ? change.currentProgress : change.previousProgress
        let isCompleted = change.isCompleted
        let isClaimed = change.isClaimed
        let didIncrease = change.progressIncreased
        let canShowAutoClaimStatus = isClaimed && (showWeeklyAutoClaimStatus || change.previousProgress >= change.target)
        let progress = CGFloat(shownProgress) / CGFloat(max(change.target, 1))
        let barColor = isClaimed ? Color.green : (isCompleted ? Color.green : (didIncrease ? Color(hex: "f5a623") : Color(hex: "d5ec26")))

        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Text(change.description)
                    .dymonFont(size: 13)
                    .foregroundColor(Color(hex: "333333"))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Spacer()
                HStack(spacing: 3) {
                    Image("emoji_coin")
                        .resizable()
                        .frame(width: 12, height: 12)
                    Text("+\(change.coinReward)")
                        .dymonFont(size: 12)
                        .foregroundColor(Color(hex: "f5a623"))
                }
            }

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 5)
                        .fill(Color.gray.opacity(0.14))
                        .frame(height: 9)
                    RoundedRectangle(cornerRadius: 5)
                        .fill(barColor)
                        .frame(width: max(8, geo.size.width * progress), height: 9)
                        .animation(.easeOut(duration: 0.75), value: shownProgress)
                }
            }
            .frame(height: 9)

            HStack {
                Text("\(shownProgress)/\(change.target)")
                    .dymonFont(size: 11)
                    .foregroundColor(Color(hex: "666666"))
                    .contentTransition(.numericText())
                Spacer()
                if canShowAutoClaimStatus {
                    Text("已自动领取")
                        .dymonFont(size: 11, weight: .bold)
                        .foregroundColor(Color.green)
                } else if isCompleted {
                    Text("已达成")
                        .dymonFont(size: 11, weight: .bold)
                        .foregroundColor(Color.green)
                } else if didIncrease {
                    Text("+\(change.currentProgress - change.previousProgress)")
                        .dymonFont(size: 11, weight: .bold)
                        .foregroundColor(Color(hex: "f5a623"))
                }
            }
        }
    }

    private func dailyTaskRow(_ task: DailyTask) -> some View {
        let isVisuallyCompleted = isTaskVisuallyCompleted(task)

        return HStack(spacing: 8) {
            // 完成状态图标
            ZStack {
                Circle()
                    .stroke(isVisuallyCompleted ? Color.green : Color.gray.opacity(0.3), lineWidth: 1.5)
                    .frame(width: 18, height: 18)
                if isVisuallyCompleted {
                    Image(systemName: "checkmark")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(.green)
                        .transition(.scale.combined(with: .opacity))
                }
            }

            ZStack(alignment: .leading) {
                Text(task.description)
                    .dymonFont(size: 13)
                    .foregroundColor(isVisuallyCompleted ? Color(hex: "333333") : Color(hex: "999999"))

                Rectangle()
                    .fill(Color.green.opacity(0.75))
                    .frame(height: 1.5)
                    .scaleEffect(x: isVisuallyCompleted ? 1 : 0, y: 1, anchor: .leading)
                    .animation(.easeInOut(duration: 0.35), value: isVisuallyCompleted)
            }

            Spacer()

            HStack(spacing: 2) {
                Image("emoji_coin")
                    .resizable()
                    .frame(width: 12, height: 12)
                Text("+\(task.coinReward)")
                    .dymonFont(size: 12)
                    .foregroundColor(isVisuallyCompleted ? Color.green : Color(hex: "999999"))
            }
        }
        .padding(.vertical, 12)
        .animation(.spring(response: 0.28, dampingFraction: 0.75), value: isVisuallyCompleted)
    }

    private func summaryRow(text: String, value: String, textSize: CGFloat = 15, valueSize: CGFloat = 15) -> some View {
        HStack {
            Text(text)
                .dymonFont(size: textSize)
                .foregroundColor(Color(hex: "333333"))
            Spacer()
            Text(value)
                .dymonFont(size: valueSize, weight: .bold)
                .foregroundColor(Color(hex: "1a1a1a"))
        }
        .padding(.vertical, 8)
    }

    private var dividerLine: some View {
        Rectangle()
            .fill(Color(hex: "414625").opacity(0.1))
            .frame(height: 1)
    }

    private func wasTaskCompletedBefore(_ task: DailyTask) -> Bool {
        previousDailyTasks.first(where: { $0.id == task.id })?.isCompleted ?? false
    }

    private func isTaskVisuallyCompleted(_ task: DailyTask) -> Bool {
        guard task.isCompleted else { return false }
        return wasTaskCompletedBefore(task) || animatedCompletedTaskIDs.contains(task.id)
    }

    private func startDailyTaskCompletionAnimation() {
        let newlyCompletedTasks = dailyTasks.filter { $0.isCompleted && !wasTaskCompletedBefore($0) }
        for (index, task) in newlyCompletedTasks.enumerated() {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25 + Double(index) * 0.22) {
                withAnimation(.spring(response: 0.28, dampingFraction: 0.72)) {
                    _ = animatedCompletedTaskIDs.insert(task.id)
                }
                HapticManager.shared.light()
            }
        }
    }
}

private extension View {
    func contentCard() -> some View {
        self
            .padding(16)
            .background(Color.white.opacity(0.94))
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            .shadow(color: Color(hex: "414625").opacity(0.08), radius: 10, y: 4)
    }
}

// MARK: - 轨迹预览动画（复用真实 GPS 路线）
struct WalkEndRoutePreview: View {
    let checkpoints: [LocationCheckpoint]
    let progress: CGFloat // 0~1，路径绘制进度

    var body: some View {
        GeometryReader { geo in
            let size = geo.size
            let raw = checkpoints
            let simplified = simplifyPoints(raw)
            let pts = normalizePoints(simplified, to: size)

            ZStack {
                RoundedRectangle(cornerRadius: 16)
                    .fill(Color(hex: "F8F5EF"))
                    .overlay(
                        RoundedRectangle(cornerRadius: 16)
                            .stroke(Color.white.opacity(0.8), lineWidth: 2)
                    )
                    .shadow(color: Color(hex: "414625").opacity(0.08), radius: 8, y: 4)

                if pts.isEmpty {
                    VStack(spacing: 8) {
                        Image("DogHead")
                            .resizable()
                            .frame(width: 46, height: 46)
                            .opacity(0.55)
                        Text("暂无路线数据")
                            .dymonFont(size: 14)
                            .foregroundColor(Color(hex: "414625").opacity(0.5))
                    }
                } else {
                    // 忠实保留 GPS 轨迹走向，避免往返路线被过度拉弯。
                    fullRoutePath(pts: pts)
                        .stroke(Color.white.opacity(0.75), style: StrokeStyle(lineWidth: 20, lineCap: .round, lineJoin: .round))
                    fullRoutePath(pts: pts)
                        .stroke(Color(hex: "D9E8A6").opacity(0.65), style: StrokeStyle(lineWidth: 8, lineCap: .round, lineJoin: .round, dash: [2, 12]))

                    // 白色描边，让主线更像贴纸
                    fullRoutePath(pts: pts)
                        .trim(from: 0, to: progress)
                        .stroke(Color.white.opacity(0.9), style: StrokeStyle(lineWidth: 18, lineCap: .round, lineJoin: .round))

                    // 动画路径：软糯的金色手绘线
                    fullRoutePath(pts: pts)
                        .trim(from: 0, to: progress)
                        .stroke(
                            LinearGradient(
                                colors: [Color(hex: "FFE96B"), Color(hex: "F5A623")],
                                startPoint: .leading,
                                endPoint: .trailing
                            ),
                            style: StrokeStyle(lineWidth: 7, lineCap: .round, lineJoin: .round)
                        )

                    if let s = pts.first {
                        endpointBadge(text: "起", color: Color(hex: "88C070"))
                            .position(s)
                    }

                    if pts.count >= 2 {
                        animatedLeader(pts: pts)
                    }
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 16))
        }
    }

    private func endpointBadge(text: String, color: Color) -> some View {
        Text(text)
            .dymonFont(size: 12, weight: .bold)
            .foregroundColor(.white)
            .frame(width: 25, height: 25)
            .background(color)
            .clipShape(Circle())
            .overlay(Circle().stroke(Color.white, lineWidth: 2))
            .shadow(color: color.opacity(0.25), radius: 4, y: 2)
    }

    // MARK: - 完整路径
    private func fullRoutePath(pts: [CGPoint]) -> Path {
        Path { path in
            guard pts.count >= 2 else { return }
            path.move(to: pts[0])

            guard pts.count > 2 else {
                path.addLine(to: pts[1])
                return
            }

            for i in 1..<pts.count - 1 {
                let previous = pts[i - 1]
                let current = pts[i]
                let next = pts[i + 1]
                let incoming = distance(from: previous, to: current)
                let outgoing = distance(from: current, to: next)
                let radius = min(10, incoming * 0.22, outgoing * 0.22)

                if radius <= 1 {
                    path.addLine(to: current)
                    continue
                }

                let before = point(from: current, toward: previous, distance: radius)
                let after = point(from: current, toward: next, distance: radius)
                path.addLine(to: before)
                path.addQuadCurve(to: after, control: current)
            }

            if let last = pts.last {
                path.addLine(to: last)
            }
        }
    }

    private func distance(from a: CGPoint, to b: CGPoint) -> CGFloat {
        hypot(a.x - b.x, a.y - b.y)
    }

    private func point(from start: CGPoint, toward end: CGPoint, distance: CGFloat) -> CGPoint {
        let total = self.distance(from: start, to: end)
        guard total > 0 else { return start }
        let ratio = min(distance / total, 1)
        return CGPoint(
            x: start.x + (end.x - start.x) * ratio,
            y: start.y + (end.y - start.y) * ratio
        )
    }

    // MARK: - 移动中的端点（狗狗图标）
    private func animatedLeader(pts: [CGPoint]) -> some View {
        let pos = pointAlongRoute(pts: pts, progress: progress)
        return ZStack {
            Circle()
                .fill(Color.white)
                .frame(width: 34, height: 34)
                .shadow(color: Color(hex: "414625").opacity(0.12), radius: 5, y: 2)
            Image("DogHead")
                .resizable()
                .frame(width: 31, height: 31)
        }
        .scaleEffect(0.96 + 0.04 * sin(progress * .pi * 6))
        .position(pos)
    }

    private func pointAlongRoute(pts: [CGPoint], progress: CGFloat) -> CGPoint {
        guard pts.count >= 2 else { return pts.first ?? .zero }
        let clampedProgress = min(max(progress, 0), 1)
        let totalSegments = pts.count - 1
        let rawProgress = clampedProgress * CGFloat(totalSegments)
        let segment = min(Int(rawProgress), totalSegments - 1)
        let fraction = rawProgress - CGFloat(segment)
        let from = pts[segment]
        let to = pts[segment + 1]
        return CGPoint(
            x: from.x + (to.x - from.x) * fraction,
            y: from.y + (to.y - from.y) * fraction
        )
    }

    // MARK: - 道格拉斯-普克简化
    private func simplifyPoints(_ points: [LocationCheckpoint], epsilon: Double = 0.00003) -> [LocationCheckpoint] {
        guard points.count > 3 else { return points }
        var maxDist: Double = 0
        var maxIdx = 0
        let first = points.first!
        let last = points.last!
        for i in 1..<points.count - 1 {
            let d = perpendicularDistance(points[i], first, last)
            if d > maxDist { maxDist = d; maxIdx = i }
        }
        if maxDist > epsilon {
            let left = Array(points[0...maxIdx])
            let right = Array(points[maxIdx..<points.count])
            return simplifyPoints(left, epsilon: epsilon).dropLast() + simplifyPoints(right, epsilon: epsilon)
        } else {
            return [first, last]
        }
    }

    private func perpendicularDistance(_ pt: LocationCheckpoint, _ a: LocationCheckpoint, _ b: LocationCheckpoint) -> Double {
        let dx = b.longitude - a.longitude
        let dy = b.latitude - a.latitude
        if dx == 0 && dy == 0 { return 0 }
        let t = ((pt.longitude - a.longitude) * dx + (pt.latitude - a.latitude) * dy) / (dx * dx + dy * dy)
        let tClamped = max(0, min(1, t))
        let px = a.longitude + tClamped * dx
        let py = a.latitude + tClamped * dy
        return hypot(pt.longitude - px, pt.latitude - py)
    }

    // MARK: - 坐标归一化
    private func normalizePoints(_ points: [LocationCheckpoint], to size: CGSize) -> [CGPoint] {
        guard !points.isEmpty else { return [] }
        let padding: CGFloat = 20
        let lats = points.map { $0.latitude }
        let lngs = points.map { $0.longitude }
        let minLat = lats.min()!
        let maxLat = lats.max()!
        let minLng = lngs.min()!
        let maxLng = lngs.max()!
        let latRange = max(maxLat - minLat, 0.00005)
        let lngRange = max(maxLng - minLng, 0.00005)
        let drawW = size.width - padding * 2
        let drawH = size.height - padding * 2
        let scale = min(drawW / CGFloat(lngRange), drawH / CGFloat(latRange))
        let offX = (drawW - CGFloat(lngRange) * scale) / 2
        let offY = (drawH - CGFloat(latRange) * scale) / 2
        return points.map { pt in
            CGPoint(
                x: padding + offX + CGFloat(pt.longitude - minLng) * scale,
                y: padding + offY + CGFloat(maxLat - pt.latitude) * scale
            )
        }
    }
}
