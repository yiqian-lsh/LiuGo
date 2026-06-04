import Foundation
import Combine
import CoreLocation

// MARK: - Milestone
struct WalkMilestone: Identifiable {
    let id: Int
    let distance: Double // meters
    let reward: Int
    var isReached: Bool = false
    var isClaimed: Bool = false
    
    var displayDistance: String {
        if distance >= 1000 {
            return String(format: "%.0fkm", distance / 1000)
        } else {
            return String(format: "%.0fm", distance)
        }
    }
}

// MARK: - Walk ViewModel
class WalkViewModel: ObservableObject {
    @Published var isWalking = false
    @Published var currentSession: WalkSession?
    @Published var duration: TimeInterval = 0
    @Published var distance: Double = 0
    @Published var currentMood: DogMood = .normal
    
    // 进度条相关
    @Published var milestones: [WalkMilestone] = []
    
    /// 中途点击里程碑已领取的零食总数（用于结束时统一结算）
    var claimedMilestoneRewards: Int = 0
    
    private let storage = StorageService.shared
    private let locationService = LocationService.shared
    private let notificationService = NotificationService.shared
    
    private var timer: Timer?
    private var stoppedTimer: Timer?
    private var stoppedDuration: TimeInterval = 0
    private var lastLocationTimestamp: Date?
    private var hasSentStationaryNotification = false // 静止10分钟通知是否已发送
    private var lastKnownSpeed: Double = 0 // 上次已知速度
    private var stationaryCheckTimer: Timer? // 后台静止检测定时器
    private var stationaryCheckTask: Task<Void, Never>? // Async 后台静止检测
    private var walkStartTime: Date? // 遛狗开始时间（用于计算最大时长）
    
    // 常量
    private let stationaryReminderSeconds: TimeInterval = 10 * 60  // 10分钟静止提醒
    private let stationaryAutoEndSeconds: TimeInterval = 20 * 60   // 20分钟静止自动结束
    private let maxWalkDurationSeconds: TimeInterval = 3 * 60 * 60  // 3小时最大时长
    
    private var cancellables = Set<AnyCancellable>()
    
    deinit {
        stopTimer()
        stopStationaryCheckTimer()
        cancellables.removeAll()
    }
    
    init() {
        setupLocationObserver()
    }
    
    private func resetMilestoneRewardState() {
        claimedMilestoneRewards = 0
        settledUnclaimedRewards = 0
        settledTotalMilestoneRewards = 0
        settledDailyGoalTreatsEarned = 0
        settledWeeklyChallengeChanges = []
    }
    
    private func resetFeedingStateIfNeeded(for session: WalkSession) {
        guard session.isTaskCompleted else { return }
        storage.user.hasFedToday = false
        storage.user.dailyFeedCount = 0
    }
    
    // MARK: - Setup
    
    private func setupLocationObserver() {
        locationService.$currentSpeed
            .receive(on: DispatchQueue.main)
            .sink { [weak self] speed in
                self?.handleSpeedChange(speed)
            }
            .store(in: &cancellables)
        
        locationService.$totalDistance
            .receive(on: DispatchQueue.main)
            .sink { [weak self] distance in
                self?.distance = distance
                self?.checkMilestones()
            }
            .store(in: &cancellables)

        locationService.$lastCredibleMovementAt
            .receive(on: DispatchQueue.main)
            .sink { [weak self] movementDate in
                guard let self = self, self.isWalking, let movementDate = movementDate else { return }
                self.lastLocationTimestamp = movementDate
                self.stoppedDuration = 0
                self.hasSentStationaryNotification = false
            }
            .store(in: &cancellables)
        
        // 记录GPS坐标点
        locationService.$currentLocation
            .receive(on: DispatchQueue.main)
            .sink { [weak self] location in
                guard let self = self, self.isWalking, let loc = location else { return }
                self.currentSession?.checkpoints.append(LocationCheckpoint(location: loc))
            }
            .store(in: &cancellables)
    }
    
    // MARK: - Milestones Helper
    
    // 获取里程碑节点位置百分比（相对于进度条）
    func getNodePositions() -> [CGFloat] {
        switch storage.dog.rank {
        case .small:
            return [0.20, 0.40, 1.00]  // 20%, 40%, 100%
        case .medium:
            return [0.25, 0.50, 1.00]  // 25%, 50%, 100%
        case .large:
            return [0.25, 0.50, 1.00]  // 25%, 50%, 100%
        case .unique:
            return [0.30, 0.60, 1.00]  // 30%, 60%, 100%
        }
    }
    
    // 获取里程碑视觉距离（用于标签显示）
    func getVisualDistance(for milestoneId: Int) -> Double {
        switch storage.dog.rank {
        case .small:
            switch milestoneId {
            case 1: return 200
            case 2: return 400
            case 3: return 1000
            default: return 0
            }
        case .medium:
            switch milestoneId {
            case 1: return 300
            case 2: return 500
            case 3: return 1000
            default: return 0
            }
        case .large:
            switch milestoneId {
            case 1: return 500
            case 2: return 1000
            case 3: return 2000
            default: return 0
            }
        case .unique:
            switch milestoneId {
            case 1: return 1000
            case 2: return 2000
            case 3: return 3000
            default: return 0
            }
        }
    }
    
    // 获取进度条最大值
    func getProgressBarMaxDistance() -> Double {
        switch storage.dog.rank {
        case .small, .medium:
            return 1000  // 1km
        case .large:
            return 2000  // 2km
        case .unique:
            return 3000  // 3km
        }
    }
    
    private func getMilestones(for rank: DogRank) -> [WalkMilestone] {
        // 触发距离
        let triggerDistances: [Double]
        switch rank {
        case .small:
            triggerDistances = [200, 400, 1000]
        case .medium:
            triggerDistances = [300, 500, 1000]
        case .large:
            triggerDistances = [500, 1000, 2000]
        case .unique:
            triggerDistances = [1000, 2000, 3000]
        }
        
        return [
            WalkMilestone(id: 1, distance: triggerDistances[0], reward: 1),
            WalkMilestone(id: 2, distance: triggerDistances[1], reward: 5),
            WalkMilestone(id: 3, distance: triggerDistances[2], reward: 5)
        ]
    }
    
    // MARK: - Walk Control
    
    func startWalk() {
        isWalking = true
        currentSession = WalkSession()
        duration = 0
        distance = 0
        resetMilestoneRewardState()
        stoppedDuration = 0
        hasSentStationaryNotification = false
        lastLocationTimestamp = Date()
        lastKnownSpeed = 0
        walkStartTime = Date()

        // 重置里程碑状态（根据狗狗段位）
        milestones = getMilestones(for: storage.dog.rank)

        locationService.startTracking()
        startTimer()
        startStationaryCheckTimer() // 启动后台静止检测定时器
        notificationService.suppressRemindersForToday()

    }
    
    func endWalk() {
        isWalking = false
        stopTimer()
        stopStationaryCheckTimer()
        locationService.stopTracking()
        
        if var session = currentSession {
            session.endTime = Date()
            session.distance = distance
            session.isActive = false
            // 计算里程碑奖励（途中已点击领取 + 未点击，使用实际随机值确保一致）
            let totalTreats = claimedMilestoneRewards + (milestones.filter { $0.isReached && !$0.isClaimed }.reduce(0) {
                $0 + getRandomReward(for: $1.id)
            })
            session.milestoneTreatsEarned = totalTreats
            resetFeedingStateIfNeeded(for: session)
            _ = storage.addWalkSession(session)
            // 发放所有里程碑零食
            if totalTreats > 0 {
                storage.addTreats(
                    totalTreats,
                    source: .walkMilestone,
                    title: "遛狗里程",
                    detail: "\(session.durationString) · \(session.distanceString)",
                    contextID: "walk:\(session.id.uuidString):milestone"
                )
            }
        }

        notificationService.cancelWalkRemindersIfNeeded(
            completedWalkCount: storage.todayCompletedWalkCount(),
            dailyGoal: storage.user.dailyTaskGoal
        )
        notificationService.restoreWalkRemindersIfNeeded(
            enabled: storage.user.walkReminderEnabled,
            completedWalkCount: storage.todayCompletedWalkCount(),
            dailyGoal: storage.user.dailyTaskGoal,
            dogName: storage.dog.name
        )

        currentSession = nil
        stoppedTimer?.invalidate()
        stoppedTimer = nil
        stoppedDuration = 0
        currentMood = .normal
        hasSentStationaryNotification = false
        lastLocationTimestamp = nil
        lastKnownSpeed = 0
        walkStartTime = nil
        resetMilestoneRewardState()

    }
    
    // MARK: - Timer
    
    private func startTimer() {
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            guard let self = self else { return }
            self.duration = self.currentSession?.duration ?? 0
            self.checkMaxDuration()
        }
    }
    
    private func stopTimer() {
        timer?.invalidate()
        timer = nil
    }
    
    // MARK: - Stationary Check Timer (后台也能工作的定时器)
    
    private func startStationaryCheckTimer() {
        // 使用 Task.sleep 实现后台检测，避免 Timer 泄露
        stationaryCheckTask = Task { [weak self] in
            guard let self = self else { return }
            while !Task.isCancelled {
                await MainActor.run { self.checkStationaryByTimestamp() }
                try? await Task.sleep(nanoseconds: 10_000_000_000) // 10秒
            }
        }
    }
    
    private func stopStationaryCheckTimer() {
        stationaryCheckTask?.cancel()
        stationaryCheckTask = nil
        stationaryCheckTimer?.invalidate()
        stationaryCheckTimer = nil
    }
    
    // MARK: - Max Duration Check (3小时)
    
    private func checkMaxDuration() {
        guard let startTime = walkStartTime else { return }
        if Date().timeIntervalSince(startTime) >= maxWalkDurationSeconds {
            autoEndWalk()
        }
    }
    
    // MARK: - Stationary Check by Timestamp (基于时间戳的静止检测，后台也能工作)
    
    private func checkStationaryByTimestamp() {
        guard isWalking else { return }
        
        if let lastTimestamp = lastLocationTimestamp {
            let timeSinceLastUpdate = Date().timeIntervalSince(lastTimestamp)
            
            // 20分钟无移动 → 自动结束
            if timeSinceLastUpdate >= stationaryAutoEndSeconds {
                autoEndWalk()
                return
            }
            
            // 10分钟无移动 → 发送提醒
            if timeSinceLastUpdate >= stationaryReminderSeconds && !hasSentStationaryNotification {
                notificationService.sendStationaryReminder()
                hasSentStationaryNotification = true
            }
        }
    }
    
    // MARK: - Speed Handling
    
    private func handleSpeedChange(_ speed: Double) {
        guard isWalking else { return }
        
        lastKnownSpeed = speed
        
        let state = locationService.getSpeedState()
        
        switch state {
        case .stopped:
            handleStopped()
        case .walking:
            handleWalking()
        case .running:
            handleRunning()
        }
    }
    
    private func handleStopped() {
        stoppedDuration = Date().timeIntervalSince(lastLocationTimestamp ?? walkStartTime ?? Date())
        
        // 静止10分钟 → 发送提醒通知（仅发送一次）
        if stoppedDuration >= stationaryReminderSeconds && !hasSentStationaryNotification {
            notificationService.sendStationaryReminder()
            hasSentStationaryNotification = true
        }
        
        if stoppedDuration >= 30 {
            currentMood = .pooping
        } else {
            currentMood = .sniffing
        }
    }

    private func autoEndWalk() {
        guard isWalking else { return }
        endWalk()
        NotificationCenter.default.post(name: .walkAutoEnded, object: nil)
    }

    func handleAppWillEnterForeground() {
        guard isWalking else { return }
        duration = currentSession?.duration ?? duration
        checkMaxDuration()
        checkStationaryByTimestamp()
    }
    
    private func handleWalking() {
        stoppedDuration = 0
        currentMood = .normal
    }
    
    private func handleRunning() {
        stoppedDuration = 0
        currentMood = .running
    }
    
    // MARK: - Poop Coin (removed: collection via UI)
    // 便便金币现在通过零食兑换获得，5个零食兑换1个便便金币
    func convertTreatsToCoins() -> Bool {
        return storage.convertTreatsToCoins(5)
    }
    
    // MARK: - Milestone Methods
    
    func checkMilestones() {
        guard isWalking else { return }
        for i in 0..<milestones.count {
            if !milestones[i].isReached && distance >= milestones[i].distance {
                milestones[i].isReached = true
            }
        }
    }
    
    func claimMilestone(id: Int) -> Int {
        guard let index = milestones.firstIndex(where: { $0.id == id }) else { return 0 }
        if milestones[index].isReached && !milestones[index].isClaimed {
            milestones[index].isClaimed = true
            let randomReward = getRandomReward(for: id)
            claimedMilestoneRewards += randomReward
            return randomReward
        }
        return 0
    }
    
    private func getRandomReward(for milestoneId: Int) -> Int {
        switch milestoneId {
        case 1:
            return Int.random(in: 1...3)  // 随机 1-3 个零食
        case 2:
            return Int.random(in: 5...8)  // 随机 5-8 个零食
        case 3:
            return Int.random(in: 10...15)  // 随机 10-15 个零食
        default:
            return 1
        }
    }
    
    var unclaimedMilestoneRewards: Int {
        // 对于未领取的里程碑，返回预计的随机范围
        var total: Int = 0
        for milestone in milestones {
            if milestone.isReached && !milestone.isClaimed {
                switch milestone.id {
                case 1:
                    total += 2  // 1-3 的中间值
                case 2:
                    total += 6  // 5-8 的中间值
                case 3:
                    total += 12  // 10-15 的中间值
                default:
                    total += 1
                }
            }
        }
        return total
    }
    
    var totalMilestoneRewards: Int {
        // 返回已领取的里程碑实际奖励总和
        return milestones.filter { $0.isReached && $0.isClaimed }.reduce(0) { $0 + $1.reward }
    }

    /// 待领取里程碑的估计奖励（取中位数，仅用于途中预览，不应与实际发放混用）
    var pendingMilestoneRewardsEstimate: Int {
        var total: Int = 0
        for milestone in milestones where milestone.isReached && !milestone.isClaimed {
            switch milestone.id {
            case 1: total += 2
            case 2: total += 6
            case 3: total += 12
            default: break
            }
        }
        return total
    }
    
    // MARK: - End Walk Without Dismiss (for popup flow)
    
    func createEndSession() -> WalkSession {
        var session = currentSession ?? WalkSession()
        session.endTime = Date()
        session.distance = distance
        session.isActive = false
        return session
    }
    
    /// 结算时计算的实际奖励结果（供 UI 读取，确保显示与发放一致）
    var settledUnclaimedRewards: Int = 0
    var settledTotalMilestoneRewards: Int = 0
    var settledDailyGoalTreatsEarned: Int = 0
    var settledWeeklyChallengeChanges: [WeeklyChallengeProgressChange] = []

    func endWalkWithoutDismiss() {
        isWalking = false
        stopTimer()
        stopStationaryCheckTimer()
        locationService.stopTracking()

        // 计算所有里程碑奖励总额（含途中已点击领取的 + 未点击的）
        var milestoneTreatsTotal = 0
        var unclaimedTreatsTotal = 0
        for milestone in milestones {
            if milestone.isReached {
                let reward = getRandomReward(for: milestone.id)
                milestoneTreatsTotal += reward
                if !milestone.isClaimed {
                    unclaimedTreatsTotal += reward
                }
            }
        }
        // 如果中途有点击领取过，已领取部分用实际随机值覆盖
        if claimedMilestoneRewards > 0 {
            milestoneTreatsTotal = claimedMilestoneRewards + unclaimedTreatsTotal
        }
        
        // 记录实际结算值，供弹窗使用（确保显示值与发放值一致）
        settledUnclaimedRewards = unclaimedTreatsTotal
        settledTotalMilestoneRewards = milestoneTreatsTotal

        // 设置 session 的里程碑奖励并保存
        if var session = currentSession {
            session.endTime = Date()
            session.distance = distance
            session.isActive = false
            session.milestoneTreatsEarned = milestoneTreatsTotal
            resetFeedingStateIfNeeded(for: session)
            let storageResult = storage.addWalkSession(session)
            settledDailyGoalTreatsEarned = storageResult.dailyGoalTreatsEarned
            settledWeeklyChallengeChanges = storageResult.weeklyChallengeChanges

            // 发放所有里程碑奖励（含途中已领取的）
            let finalTreatsTotal = claimedMilestoneRewards + unclaimedTreatsTotal
            if finalTreatsTotal > 0 {
                storage.addTreats(
                    finalTreatsTotal,
                    source: .walkMilestone,
                    title: "遛狗里程",
                    detail: "\(session.durationString) · \(session.distanceString)",
                    contextID: "walk:\(session.id.uuidString):milestone"
                )
            }
        }
        
        notificationService.cancelWalkRemindersIfNeeded(
            completedWalkCount: storage.todayCompletedWalkCount(),
            dailyGoal: storage.user.dailyTaskGoal
        )
        notificationService.restoreWalkRemindersIfNeeded(
            enabled: storage.user.walkReminderEnabled,
            completedWalkCount: storage.todayCompletedWalkCount(),
            dailyGoal: storage.user.dailyTaskGoal,
            dogName: storage.dog.name
        )

        currentSession = nil
        stoppedTimer?.invalidate()
        stoppedTimer = nil
        stoppedDuration = 0
        currentMood = .normal
        hasSentStationaryNotification = false
        lastLocationTimestamp = nil
        lastKnownSpeed = 0
        walkStartTime = nil

        storage.saveData()
    }
    
    // MARK: - Formatting
    
    var isCurrentWalkComplete: Bool {
        duration > 5 * 60 && distance > 200
    }
    
    var durationString: String {
        let totalSeconds = Int(duration)
        let hours = totalSeconds / 3600
        let minutes = (totalSeconds % 3600) / 60
        let seconds = totalSeconds % 60
        
        if hours > 0 {
            return String(format: "%02d:%02d:%02d", hours, minutes, seconds)
        } else {
            return String(format: "%02d:%02d", minutes, seconds)
        }
    }
    
    var distanceString: String {
        if distance >= 1000 {
            return String(format: "%.2f km", distance / 1000)
        } else {
            return String(format: "%.0f m", distance)
        }
    }
}
