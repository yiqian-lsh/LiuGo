import Foundation

// MARK: - Storage Service
class StorageService: ObservableObject {
    static let shared = StorageService()

    private let userDefaults = UserDefaults.standard
    private let cloudStore = NSUbiquitousKeyValueStore.default

    // Keys
    private let kUser = "walkdog_user"
    private let kDog = "walkdog_dog"
    private let kWalkSessions = "walkdog_walk_sessions"
    private let kPurchasedItems = "walkdog_purchased_items"
    private let kEquippedItems = "walkdog_equipped_items"
    private let kRewardRecords = "walkdog_reward_records"
    private let kStorageSchemaVersion = "liugo_storage_schema_version"
    private let kLocalUpdatedAt = "liugo_local_updated_at"
    private let kCloudUpdatedAt = "liugo_cloud_updated_at"
    private let kPrivacyConsentAccepted = "liugo_privacy_consent_accepted"
    private let currentStorageSchemaVersion = 2
    private let backupSuffix = ".backup"
    private let corruptSuffix = ".corrupt"

    @Published var user: User = .default
    @Published var dog: Dog = .default
    @Published var walkSessions: [WalkSession] = []
    @Published var purchasedItems: Set<String> = []
    @Published var equippedItems: Set<String> = []
    @Published var rewardRecords: [RewardRecord] = []

    /// 批量操作中跳过 saveData，由外部统一保存
    private var isBatchingSaves = false
    private var isCloudSyncConfigured = false

    struct WalkSessionStorageResult {
        let savedSession: WalkSession
        let dailyGoalTreatsEarned: Int
        let weeklyChallengeChanges: [WeeklyChallengeProgressChange]
    }

    private init() {}

    var hasAcceptedPrivacyConsent: Bool {
        userDefaults.bool(forKey: kPrivacyConsentAccepted)
    }

    func acceptPrivacyConsent() {
        userDefaults.set(true, forKey: kPrivacyConsentAccepted)
        loadData()
    }

    private func configureCloudSyncIfAllowed() {
        guard hasAcceptedPrivacyConsent, !isCloudSyncConfigured else { return }
        isCloudSyncConfigured = true
        // 监听 iCloud 推送
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(cloudStoreDidChange),
            name: NSUbiquitousKeyValueStore.didChangeExternallyNotification,
            object: cloudStore
        )
        // 首次启动时请求 iCloud 同步
        cloudStore.synchronize()
    }

    @objc private func cloudStoreDidChange(_ notification: Notification) {
        guard let reason = notification.userInfo?[NSUbiquitousKeyValueStoreChangeReasonKey] as? Int else { return }
        // ServerChange(0) / InitialSyncChange(1) / QuotaViolationChange(2) / AccountChange(3)
        if reason == 0 || reason == 1 {
            DispatchQueue.main.async { [weak self] in
                guard let self = self else { return }
                // 只有云端明确更新时才覆盖本地，避免旧云端状态冲掉本机数据
                self.loadFromCloudIfNewer()
                self.runStorageMigrationsIfNeeded()
                self.sanitizeLoadedData()
                self.saveLocal()
            }
        }
    }

    // MARK: - Load & Save

    /// 从 iCloud 加载数据（不包含 WalkSessions，避免超 1MB 限制）
    private func loadFromCloud() {
        guard hasAcceptedPrivacyConsent else { return }
        // User
        if let userData = cloudStore.data(forKey: kUser),
           let decodedUser = try? JSONDecoder().decode(User.self, from: userData) {
            user = decodedUser
        }

        // Dog
        if let dogData = cloudStore.data(forKey: kDog),
           let decodedDog = try? JSONDecoder().decode(Dog.self, from: dogData) {
            dog = decodedDog
            if dog.name == "小白" { dog.name = "Lucky"; saveLocal() }
        }

        // Purchased Items
        if let items = cloudStore.array(forKey: kPurchasedItems) as? [String] {
            purchasedItems = Set(items)
        }

        // Equipped Items
        if let items = cloudStore.array(forKey: kEquippedItems) as? [String] {
            equippedItems = Set(items)
        }

        user.dailyTaskGoal = dog.intensity.intValue
    }

    private var hasLocalData: Bool {
        userDefaults.data(forKey: kUser) != nil ||
        userDefaults.data(forKey: kDog) != nil ||
        userDefaults.array(forKey: kPurchasedItems) != nil ||
        userDefaults.array(forKey: kEquippedItems) != nil
    }

    private func ensureLocalTimestampForExistingData() {
        guard userDefaults.object(forKey: kLocalUpdatedAt) == nil, hasLocalData else { return }
        userDefaults.set(Date().timeIntervalSince1970, forKey: kLocalUpdatedAt)
    }

    private func markLocalUpdated() {
        userDefaults.set(Date().timeIntervalSince1970, forKey: kLocalUpdatedAt)
    }

    /// 仅当云端有明确更新时才覆盖本地，避免旧云数据回写造成金币/装扮丢失。
    private func loadFromCloudIfNewer() {
        guard hasAcceptedPrivacyConsent else { return }
        guard cloudStore.data(forKey: kUser) != nil else { return }

        let cloudUpdatedAt = cloudStore.double(forKey: kCloudUpdatedAt)
        let localUpdatedAt = userDefaults.double(forKey: kLocalUpdatedAt)

        if cloudUpdatedAt == 0, hasLocalData {
            return
        }

        guard !hasLocalData || cloudUpdatedAt >= localUpdatedAt else { return }
        loadFromCloud()
        userDefaults.set(cloudUpdatedAt > 0 ? cloudUpdatedAt : Date().timeIntervalSince1970, forKey: kLocalUpdatedAt)
    }

    /// 首次启动：如果本地有数据而云端没有，将本地推送到云端
    private func migrateLocalToCloudIfNeeded() {
        guard hasAcceptedPrivacyConsent else { return }
        if cloudStore.data(forKey: kUser) != nil { return }

        // 云端无数据，推送本地（不包含 WalkSessions，避免超 1MB）
        if let encodedUser = userDefaults.data(forKey: kUser) {
            cloudStore.set(encodedUser, forKey: kUser)
        }
        if let encodedDog = userDefaults.data(forKey: kDog) {
            cloudStore.set(encodedDog, forKey: kDog)
        }
        for key in [kPurchasedItems, kEquippedItems] {
            if let arr = userDefaults.stringArray(forKey: key) {
                cloudStore.set(arr, forKey: key)
            }
        }
        cloudStore.set(userDefaults.double(forKey: kLocalUpdatedAt), forKey: kCloudUpdatedAt)
        cloudStore.synchronize()
    }

    func loadData() {
        configureCloudSyncIfAllowed()

        // 1. 先从本地加载（立即可用）
        loadLocal()
        ensureLocalTimestampForExistingData()

        // 2. 首次：云端无数据时，将本地数据推送到云端
        if hasAcceptedPrivacyConsent {
            migrateLocalToCloudIfNeeded()
        }
        
        // 3. 尝试从 iCloud 恢复明确更新的数据
        if hasAcceptedPrivacyConsent {
            loadFromCloudIfNewer()
        }
        runStorageMigrationsIfNeeded()
        sanitizeLoadedData()

        // 4. 保存到本地确保一致
        ensureWeeklyChallengesReady()
        saveLocal()
    }

    /// App 从后台回到前台时调用：检查跨天/跨周刷新 + 同步 iCloud
    func onAppWillEnterForeground() {
        guard hasAcceptedPrivacyConsent else { return }
        configureCloudSyncIfAllowed()

        // 从 iCloud 拉取明确更新的数据（其他设备可能有改动）
        loadFromCloudIfNewer()
        runStorageMigrationsIfNeeded()
        sanitizeLoadedData()
        saveLocal()

        // 检查并刷新每日任务、周挑战
        checkAndRefreshTimeBasedTasks()
        ensureWeeklyChallengesReady()

        // 推送到云端
        saveToCloud()
    }

    /// 检查跨天/跨周，自动刷新任务
    private func checkAndRefreshTimeBasedTasks() {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())

        // 检查是否跨天
        if let lastDate = user.dailyTasksDate {
            let lastDay = calendar.startOfDay(for: lastDate)
            if lastDay < today {
                // 跨天了，刷新每日任务和重置每日计数
                user.dailyFeedCount = 0
                user.dailyGachaCount = 0
                user.dailyGachaDate = Date()
                refreshDailyTasks()
            }
        }

        // 检查是否跨周
        let now = Date()
        if let lastDate = user.weeklyChallengesDate {
            if calendar.component(.weekOfYear, from: lastDate) != calendar.component(.weekOfYear, from: now)
                || calendar.component(.yearForWeekOfYear, from: lastDate) != calendar.component(.yearForWeekOfYear, from: now) {
                refreshWeeklyChallenges()
            }
        } else {
            refreshWeeklyChallenges()
        }
    }

    private func loadLocal() {
        user = decodeLocal(User.self, forKey: kUser, fallback: .default)

        dog = decodeLocal(Dog.self, forKey: kDog, fallback: .default)
        if dog.name == "小白" {
            dog.name = "Lucky"
        }

        walkSessions = decodeLocal([WalkSession].self, forKey: kWalkSessions, fallback: [])
        rewardRecords = decodeLocal([RewardRecord].self, forKey: kRewardRecords, fallback: [])

        // Load Purchased Items
        if let items = userDefaults.stringArray(forKey: kPurchasedItems) {
            purchasedItems = Set(items)
        }

        // Load Equipped Items
        if let items = userDefaults.stringArray(forKey: kEquippedItems) {
            equippedItems = Set(items)
        }

        runStorageMigrationsIfNeeded()
        sanitizeLoadedData()
        migrateLegacyRewardRecordsIfNeeded()
    }

    func saveData() {
        guard !isBatchingSaves else { return }
        markLocalUpdated()
        saveLocal()
        saveToCloud()
    }

    /// 仅写入本地 UserDefaults（不触发 iCloud）
    private func saveLocal() {
        setEncoded(user, forKey: kUser)
        setEncoded(dog, forKey: kDog)
        setEncoded(walkSessions, forKey: kWalkSessions)
        setEncoded(rewardRecords, forKey: kRewardRecords)
        userDefaults.set(Array(purchasedItems), forKey: kPurchasedItems)
        userDefaults.set(Array(equippedItems), forKey: kEquippedItems)
        userDefaults.set(currentStorageSchemaVersion, forKey: kStorageSchemaVersion)
    }

    /// 仅写入 iCloud（不包含 WalkSessions，避免超 1MB 限制）
    private func saveToCloud() {
        guard hasAcceptedPrivacyConsent else { return }
        if let encodedUser = try? JSONEncoder().encode(user) {
            cloudStore.set(encodedUser, forKey: kUser)
        }
        if let encodedDog = try? JSONEncoder().encode(dog) {
            cloudStore.set(encodedDog, forKey: kDog)
        }
        cloudStore.set(Array(purchasedItems), forKey: kPurchasedItems)
        cloudStore.set(Array(equippedItems), forKey: kEquippedItems)
        cloudStore.set(userDefaults.double(forKey: kLocalUpdatedAt), forKey: kCloudUpdatedAt)
        cloudStore.synchronize()
    }

    private func decodeLocal<T: Decodable>(_ type: T.Type, forKey key: String, fallback: T) -> T {
        let decoder = JSONDecoder()
        if let data = userDefaults.data(forKey: key) {
            if let decoded = try? decoder.decode(T.self, from: data) {
                return decoded
            }
            preserveCorruptData(data, forKey: key)
        }

        let backupKey = key + backupSuffix
        if let backupData = userDefaults.data(forKey: backupKey),
           let decoded = try? decoder.decode(T.self, from: backupData) {
            userDefaults.set(backupData, forKey: key)
            return decoded
        }

        return fallback
    }

    private func setEncoded<T: Encodable>(_ value: T, forKey key: String) {
        guard let encoded = try? JSONEncoder().encode(value) else { return }
        if let existing = userDefaults.data(forKey: key), existing != encoded {
            userDefaults.set(existing, forKey: key + backupSuffix)
        }
        userDefaults.set(encoded, forKey: key)
    }

    private func preserveCorruptData(_ data: Data, forKey key: String) {
        let corruptKey = key + corruptSuffix
        if userDefaults.data(forKey: corruptKey) == nil {
            userDefaults.set(data, forKey: corruptKey)
        }
    }

    private func runStorageMigrationsIfNeeded() {
        let storedVersion = userDefaults.integer(forKey: kStorageSchemaVersion)
        guard storedVersion < currentStorageSchemaVersion else { return }

        if user.totalWalks == 0 && !walkSessions.isEmpty {
            let completed = walkSessions.filter { $0.isTaskCompleted }
            user.totalWalks = completed.count
            user.totalDistance = completed.reduce(0) { $0 + $1.distance }
            user.totalDuration = completed.reduce(0) { $0 + $1.duration }
        }

        rewardRecords = rewardRecords.map { record in
            guard record.title == "遛狗里程碑" else { return record }
            return RewardRecord(
                id: record.id,
                date: record.date,
                kind: record.kind,
                amount: record.amount,
                source: record.source,
                title: "遛狗里程",
                detail: record.detail,
                contextID: record.contextID
            )
        }

        userDefaults.set(currentStorageSchemaVersion, forKey: kStorageSchemaVersion)
    }

    private func sanitizeLoadedData() {
        user.coins = max(0, user.coins)
        user.treats = max(0, user.treats)
        user.streakDays = max(0, user.streakDays)
        user.dailyTaskGoal = dog.intensity.intValue
        user.dailyFeedCount = max(0, user.dailyFeedCount)
        user.dailyGachaCount = max(0, user.dailyGachaCount)
        user.totalWalks = max(0, user.totalWalks)
        user.totalDistance = max(0, user.totalDistance)
        user.totalDuration = max(0, user.totalDuration)
        user.excuseNotes = min(max(0, user.excuseNotes), 30)

        walkSessions = Array(
            Dictionary(grouping: walkSessions, by: \.id)
                .compactMap { $0.value.first }
        )
        .sorted { $0.startTime < $1.startTime }

        let validOutfitIDs = Set(ShopItem.outfits.map(\.id))
        let validPropIDs = Set(ShopItem.props.map(\.id))
        purchasedItems = purchasedItems.intersection(validOutfitIDs.union(validPropIDs))
        equippedItems = equippedItems.intersection(validOutfitIDs).intersection(purchasedItems)
    }

    // MARK: - Reward Records

    private func appendRewardRecord(
        kind: RewardRecord.RewardKind,
        amount: Int,
        source: RewardRecord.RewardSource,
        title: String,
        detail: String = "",
        contextID: String? = nil,
        date: Date = Date()
    ) {
        guard amount > 0 else { return }
        if let contextID,
           rewardRecords.contains(where: { $0.contextID == contextID && $0.kind == kind && $0.amount == amount }) {
            return
        }

        rewardRecords.append(
            RewardRecord(
                date: date,
                kind: kind,
                amount: amount,
                source: source,
                title: title,
                detail: detail,
                contextID: contextID
            )
        )
    }

    func recordReward(
        kind: RewardRecord.RewardKind,
        amount: Int,
        source: RewardRecord.RewardSource,
        title: String,
        detail: String = "",
        contextID: String? = nil,
        date: Date = Date()
    ) {
        appendRewardRecord(
            kind: kind,
            amount: amount,
            source: source,
            title: title,
            detail: detail,
            contextID: contextID,
            date: date
        )
        saveData()
    }

    private func migrateLegacyRewardRecordsIfNeeded() {
        guard rewardRecords.isEmpty else { return }

        for session in walkSessions where session.endTime != nil {
            let date = session.endTime ?? session.startTime
            if session.milestoneTreatsEarned > 0 {
                appendRewardRecord(
                    kind: .treat,
                    amount: session.milestoneTreatsEarned,
                    source: .walkMilestone,
                    title: "遛狗里程",
                    detail: "\(session.durationString) · \(session.distanceString)",
                    contextID: "legacy:\(session.id.uuidString):milestone",
                    date: date
                )
            }
            if session.dailyTaskCoinsEarned > 0 {
                appendRewardRecord(
                    kind: .coin,
                    amount: session.dailyTaskCoinsEarned,
                    source: .dailyTask,
                    title: "每日任务",
                    detail: "\(session.durationString) · \(session.distanceString)",
                    contextID: "legacy:\(session.id.uuidString):daily-task",
                    date: date
                )
            }
        }
    }

    // MARK: - Daily Random Tasks

    /// 每天从4个分类中随机选3个，每分类各抽1个
    func refreshDailyTasks() {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())

        if let lastDate = user.dailyTasksDate {
            let lastDay = calendar.startOfDay(for: lastDate)
            if lastDay >= today { return }
        }

        // 重置每日喂食计数（新旧天交替）
        user.dailyFeedCount = 0

        // 随机选3个分类
        let selectedCategories = DailyTask.TaskCategory.allCases.shuffled().prefix(3)

        user.dailyTasks = selectedCategories.enumerated().map { i, category in
            guard let pool = DailyTask.pools[category],
                  let task = pool.randomElement() else {
                // fallback: 永远不会执行
                return DailyTask(id: "dt_\(today.timeIntervalSince1970)_\(i)", description: "", coinReward: 0, type: .walkOnce)
            }
            return DailyTask(
                id: "dt_\(today.timeIntervalSince1970)_\(i)",
                description: task.description,
                coinReward: task.coinReward,
                type: task.type
            )
        }
        user.dailyTasksDate = Date()
        saveData()
    }

    @discardableResult
    func updateDailyTasksAfterWalk(distance: Double, duration: TimeInterval) -> Int {
        var totalCoins = 0
        let todayStats = currentDayCompletedWalkStats(
            includingAdditionalDistance: distance,
            additionalDuration: duration,
            additionalWalkCount: 1
        )
        for i in 0..<user.dailyTasks.count {
            if user.dailyTasks[i].isCompleted { continue }
            var done = false
            switch user.dailyTasks[i].type {
            case .walkOnce:  done = true
            case .walkTwice: done = todayStats.walkCount >= 2
            case .walk1km:   done = todayStats.totalDistance >= 1000
            case .walk1_5km: done = todayStats.totalDistance >= 1500
            case .walk2km:   done = todayStats.totalDistance >= 2000
            case .walk10Min: done = todayStats.totalDuration >= 10 * 60
            case .walk20Min: done = todayStats.totalDuration >= 20 * 60
            case .walk30Min: done = todayStats.totalDuration >= 30 * 60
            default: break
            }
            if done {
                user.dailyTasks[i].isCompleted = true
                let task = user.dailyTasks[i]
                addCoins(
                    task.coinReward,
                    source: .dailyTask,
                    title: "每日任务",
                    detail: task.description,
                    contextID: "daily-task:\(task.id)"
                )
                totalCoins += task.coinReward
            }
        }
        if totalCoins > 0 { saveData() }
        return totalCoins
    }

    /// 今日已完成的遛狗次数
    func todayCompletedWalkCount() -> Int {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        return walkSessions.filter { session in
            guard let endTime = session.endTime else { return false }
            return session.isTaskCompleted && calendar.startOfDay(for: endTime) == today
        }.count
    }

    private func currentDayCompletedWalkStats(
        includingAdditionalDistance distance: Double = 0,
        additionalDuration duration: TimeInterval = 0,
        additionalWalkCount: Int = 0
    ) -> (walkCount: Int, totalDistance: Double, totalDuration: TimeInterval) {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let completedSessionsToday = walkSessions.filter { session in
            guard let endTime = session.endTime else { return false }
            return session.isTaskCompleted && calendar.startOfDay(for: endTime) == today
        }

        let walkCount = completedSessionsToday.count + additionalWalkCount
        let totalDistance = completedSessionsToday.reduce(distance) { $0 + $1.distance }
        let totalDuration = completedSessionsToday.reduce(duration) { $0 + $1.duration }
        return (walkCount, totalDistance, totalDuration)
    }

    @discardableResult
    func updateDailyTasksAfterSignIn() -> Int {
        for i in 0..<user.dailyTasks.count {
            if !user.dailyTasks[i].isCompleted && user.dailyTasks[i].type == .signIn {
                let task = user.dailyTasks[i]
                let coins = task.coinReward
                user.dailyTasks[i].isCompleted = true
                addCoins(
                    coins,
                    source: .dailyTask,
                    title: "每日任务",
                    detail: task.description,
                    contextID: "daily-task:\(task.id)"
                )
                saveData()
                return coins
            }
        }
        return 0
    }

    func completeDailyTask(type: DailyTask.TaskType) {
        for i in 0..<user.dailyTasks.count {
            if !user.dailyTasks[i].isCompleted && user.dailyTasks[i].type == type {
                let task = user.dailyTasks[i]
                user.dailyTasks[i].isCompleted = true
                addCoins(
                    task.coinReward,
                    source: .dailyTask,
                    title: "每日任务",
                    detail: task.description,
                    contextID: "daily-task:\(task.id)"
                )
                saveData()
                return
            }
        }
    }

    // MARK: - Weekly Challenges

    /// 每周从3个分类各抽1个
    func refreshWeeklyChallenges() {
        let calendar = Calendar.current
        let now = Date()
        if let lastDate = user.weeklyChallengesDate {
            if calendar.component(.weekOfYear, from: lastDate) == calendar.component(.weekOfYear, from: now),
               calendar.component(.yearForWeekOfYear, from: lastDate) == calendar.component(.yearForWeekOfYear, from: now),
               !user.weeklyChallenges.isEmpty {
                return
            }
        }

        user.weeklyChallenges = WeeklyChallenge.ChallengeCategory.allCases.compactMap { category in
            guard let pool = WeeklyChallenge.categoryPools[category],
                  let wc = pool.randomElement() else { return nil }
            return WeeklyChallenge(id: wc.id, description: wc.description, coinReward: wc.coinReward, type: wc.type, target: wc.target)
        }
        user.weeklyChallengesDate = Date()
        saveData()
    }

    func ensureWeeklyChallengesReady() {
        refreshWeeklyChallenges()
        recalculateWeeklyChallengesProgress()
    }

    private func recalculateWeeklyChallengesProgress(includingAdditionalSession session: WalkSession? = nil) {
        let stats = currentWeekCompletedWalkStats(includingAdditionalSession: session)
        var changed = false

        for i in 0..<user.weeklyChallenges.count {
            var challenge = user.weeklyChallenges[i]
            let newProgress = weeklyProgress(for: challenge, stats: stats)
            if challenge.progress != newProgress {
                challenge.progress = newProgress
                user.weeklyChallenges[i] = challenge
                changed = true
            }
        }

        if autoClaimCompletedWeeklyChallenges() {
            changed = true
        }

        if changed { saveData() }
    }

    private func weeklyProgressChanges(
        before: [WeeklyChallenge],
        after: [WeeklyChallenge]
    ) -> [WeeklyChallengeProgressChange] {
        after.compactMap { current in
            guard let previous = before.first(where: { $0.id == current.id }) else { return nil }
            return WeeklyChallengeProgressChange(
                id: current.id,
                description: current.description,
                coinReward: current.coinReward,
                target: current.target,
                previousProgress: previous.progress,
                currentProgress: current.progress,
                isClaimed: current.isClaimed
            )
        }
    }

    func updateWeeklyChallengesAfterWalk(distance: Double, duration: TimeInterval) {
        recalculateWeeklyChallengesProgress()
    }

    private func currentWeekCompletedWalkStats(
        includingAdditionalDistance distance: Double = 0,
        additionalDuration duration: TimeInterval = 0,
        includingAdditionalSession additionalSession: WalkSession? = nil
    ) -> (walkCount: Int, totalDistance: Double, totalDuration: TimeInterval, signInCount: Int) {
        let calendar = Calendar.current
        let now = Date()
        let currentWeek = calendar.component(.weekOfYear, from: now)
        let currentWeekYear = calendar.component(.yearForWeekOfYear, from: now)

        let completedSessionsThisWeek = walkSessions.filter { session in
            guard session.isTaskCompleted, let endTime = session.endTime else { return false }
            return calendar.component(.weekOfYear, from: endTime) == currentWeek
                && calendar.component(.yearForWeekOfYear, from: endTime) == currentWeekYear
        }

        var walkCount = completedSessionsThisWeek.count
        var totalDistance = completedSessionsThisWeek.reduce(distance) { $0 + $1.distance }
        var totalDuration = completedSessionsThisWeek.reduce(duration) { $0 + $1.duration }

        if let additionalSession,
           additionalSession.isTaskCompleted,
           let endTime = additionalSession.endTime,
           calendar.component(.weekOfYear, from: endTime) == currentWeek,
           calendar.component(.yearForWeekOfYear, from: endTime) == currentWeekYear {
            walkCount += 1
            totalDistance += additionalSession.distance
            totalDuration += additionalSession.duration
        }

        let signInCount = signInHistoryThisWeek(currentWeek: currentWeek, currentWeekYear: currentWeekYear).count
        return (walkCount, totalDistance, totalDuration, signInCount)
    }

    private func signInHistoryThisWeek(currentWeek: Int, currentWeekYear: Int) -> [Date] {
        let calendar = Calendar.current
        return user.signInHistory.filter { date in
            calendar.component(.weekOfYear, from: date) == currentWeek
                && calendar.component(.yearForWeekOfYear, from: date) == currentWeekYear
        }
    }

    private func weeklyProgress(
        for challenge: WeeklyChallenge,
        stats: (walkCount: Int, totalDistance: Double, totalDuration: TimeInterval, signInCount: Int)
    ) -> Int {
        switch challenge.type {
        case .walkCount:
            return min(stats.walkCount, challenge.target)
        case .totalDistance:
            return min(Int(stats.totalDistance / 1000), challenge.target)
        case .totalDuration:
            return min(Int(stats.totalDuration / 60), challenge.target)
        case .signInStreak:
            return min(stats.signInCount, challenge.target)
        }
    }

    func updateWeeklyChallengesAfterSignIn() {
        recalculateWeeklyChallengesProgress()
    }

    func claimWeeklyChallenge(_ challengeId: String) -> Bool {
        guard let idx = user.weeklyChallenges.firstIndex(where: { $0.id == challengeId && !$0.isClaimed && $0.isCompleted }) else { return false }
        return claimWeeklyChallenge(at: idx)
    }

    @discardableResult
    private func autoClaimCompletedWeeklyChallenges() -> Bool {
        var didClaim = false

        for idx in user.weeklyChallenges.indices {
            if user.weeklyChallenges[idx].isCompleted && !user.weeklyChallenges[idx].isClaimed {
                didClaim = claimWeeklyChallenge(at: idx) || didClaim
            }
        }

        return didClaim
    }

    @discardableResult
    private func claimWeeklyChallenge(at idx: Int) -> Bool {
        guard user.weeklyChallenges.indices.contains(idx),
              !user.weeklyChallenges[idx].isClaimed,
              user.weeklyChallenges[idx].isCompleted else { return false }

        let challenge = user.weeklyChallenges[idx]
        user.weeklyChallenges[idx].isClaimed = true
        addCoins(
            challenge.coinReward,
            source: .weeklyChallenge,
            title: "周挑战",
            detail: challenge.description,
            contextID: "weekly-challenge:\(challenge.id):\(user.weeklyChallengesDate?.timeIntervalSince1970 ?? 0)"
        )
        return true
    }

    // MARK: - User Operations

    func addCoins(
        _ amount: Int,
        source: RewardRecord.RewardSource? = nil,
        title: String = "金币奖励",
        detail: String = "",
        contextID: String? = nil,
        date: Date = Date()
    ) {
        guard amount > 0 else { return }
        user.coins += amount
        if let source {
            appendRewardRecord(
                kind: .coin,
                amount: amount,
                source: source,
                title: title,
                detail: detail,
                contextID: contextID,
                date: date
            )
        }
        saveData()
    }

    func subtractCoins(_ amount: Int) -> Bool {
        if user.coins >= amount {
            user.coins -= amount
            saveData()
            return true
        }
        return false
    }

    func addTreats(
        _ amount: Int,
        source: RewardRecord.RewardSource? = nil,
        title: String = "零食奖励",
        detail: String = "",
        contextID: String? = nil,
        date: Date = Date()
    ) {
        guard amount > 0 else { return }
        user.treats += amount
        if let source {
            appendRewardRecord(
                kind: .treat,
                amount: amount,
                source: source,
                title: title,
                detail: detail,
                contextID: contextID,
                date: date
            )
        }
        saveData()
    }

    func subtractTreats(_ amount: Int) -> Bool {
        if user.treats >= amount {
            user.treats -= amount
            saveData()
            return true
        }
        return false
    }

    // MARK: - Daily Gacha Limit

    static let maxDailyGacha = 3

    /// 返回今日剩余扭蛋次数，跨天自动重置
    func dailyGachaRemaining() -> Int {
        let today = Calendar.current.startOfDay(for: Date())
        if let lastDate = user.dailyGachaDate {
            let lastDay = Calendar.current.startOfDay(for: lastDate)
            if lastDay != today {
                user.dailyGachaCount = 0
                user.dailyGachaDate = Date()
                saveData()
            }
        }
        return max(0, Self.maxDailyGacha - user.dailyGachaCount)
    }

    /// 记录一次扭蛋，返回是否成功（未达上限）
    @discardableResult
    func recordGacha() -> Bool {
        _ = dailyGachaRemaining()  // 先检查是否跨天
        guard user.dailyGachaCount < Self.maxDailyGacha else { return false }
        user.dailyGachaCount += 1
        user.dailyGachaDate = Date()
        saveData()
        return true
    }

    /// 用零食兑换便便金币，兑换比例 5:1
    func convertTreatsToCoins(_ treatsAmount: Int) -> Bool {
        guard treatsAmount > 0, user.treats >= treatsAmount else { return false }
        let coinsEarned = treatsAmount / 5
        guard coinsEarned > 0 else { return false }
        user.treats -= treatsAmount
        addCoins(
            coinsEarned,
            source: .exchange,
            title: "零食兑换",
            detail: "消耗 \(treatsAmount) 个零食",
            contextID: nil
        )
        saveData()
        return true
    }

    // MARK: - Sign-in Operations

    /// 签到（仅累计天数，不自动发放金币奖励）
    /// 返回: (streakContinued, milestoneReward)，milestoneReward 为里程碑奖励金币数（>0 表示需用户在 UI 中点击领取）
    func signIn() -> (streakContinued: Bool, milestoneReward: Int)? {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())

        // 检查今天是否已经签到
        if let lastDate = user.lastSignInDate {
            let lastSignIn = calendar.startOfDay(for: lastDate)
            if lastSignIn == today {
                return nil // 今天已经签到
            }

            // 检查是否是连续的
            let yesterday = calendar.date(byAdding: .day, value: -1, to: today)!
            if lastSignIn == yesterday {
                user.streakDays += 1
            } else if lastSignIn < yesterday {
                // 断签：尝试用请假条恢复
                let gapDays = calendar.dateComponents([.day], from: lastSignIn, to: today).day ?? 2
                let missedDays = gapDays - 1  // 完整缺失的天数（至少1天）
                if user.excuseNotes >= missedDays {
                    user.excuseNotes -= missedDays
                    user.streakDays += 1  // 续上
                } else {
                    user.streakDays = 1  // 断开
                }
            }
        } else {
            user.streakDays = 1 // 第一次签到
        }

        user.lastSignInDate = Date()
        user.signInHistory.append(Date())

        // 计算里程碑奖励（但不发放，由 UI 点击领取）
        let reward = SignInMilestone.reward(for: user.streakDays)

        saveData()
        return (user.streakDays > 1, reward)
    }

    /// 领取签到里程碑奖励
    func claimSignInMilestoneReward(_ reward: Int) {
        guard reward > 0 else { return }
        let milestoneDays = SignInMilestone.milestones
            .filter { $0.coinReward == reward && user.streakDays >= $0.days && !user.claimedMilestoneDays.contains($0.days) }
            .map { $0.days }
        let firstMilestoneDay = milestoneDays.first ?? user.streakDays
        addCoins(
            reward,
            source: .signIn,
            title: "签到里程碑",
            detail: "连续签到 \(firstMilestoneDay) 天",
            contextID: "sign-in-milestone:\(firstMilestoneDay)"
        )
        // 记录此里程碑已领取
        for days in milestoneDays {
            if !user.claimedMilestoneDays.contains(days) {
                user.claimedMilestoneDays.append(days)
            }
        }
        saveData()
    }

    // MARK: - Walk Session Operations

    @discardableResult
    func addWalkSession(_ session: WalkSession) -> WalkSessionStorageResult {
        isBatchingSaves = true

        var updatedSession = session
        var dailyGoalTreatsEarned = 0
        var weeklyChanges: [WeeklyChallengeProgressChange] = []

        // 如果遛狗成功，更新每日随机任务和周挑战
        if session.isTaskCompleted {
            ensureWeeklyChallengesReady()
            let weeklyBefore = user.weeklyChallenges
            let completedWalksBefore = todayCompletedWalkCount()
            let dailyGoal = max(1, user.dailyTaskGoal)

            refreshDailyTasks()
            let walkCoins = updateDailyTasksAfterWalk(distance: session.distance, duration: session.duration)
            updatedSession.dailyTaskCoinsEarned = walkCoins

            // 累加历史总览
            user.totalWalks += 1
            user.totalDistance += session.distance
            user.totalDuration += session.duration

            // 自动签到（如果今天还没签到）
            if !hasSignedInToday {
                if signIn() != nil {
                    let signInCoins = updateDailyTasksAfterSignIn()
                    updatedSession.dailyTaskCoinsEarned += signInCoins
                    updateWeeklyChallengesAfterSignIn()
                }
            }

            if completedWalksBefore < dailyGoal && completedWalksBefore + 1 >= dailyGoal {
                dailyGoalTreatsEarned = 10
                let dayKey = Calendar.current.startOfDay(for: session.endTime ?? Date()).timeIntervalSince1970
                addTreats(
                    dailyGoalTreatsEarned,
                    source: .dailyTask,
                    title: "强度目标奖励",
                    detail: "今日完成 \(dailyGoal)/\(dailyGoal) 次遛狗",
                    contextID: "daily-walk-goal:\(Int(dayKey)):\(dailyGoal)"
                )
            }

            recalculateWeeklyChallengesProgress(includingAdditionalSession: session)
            weeklyChanges = weeklyProgressChanges(before: weeklyBefore, after: user.weeklyChallenges)
        }

        walkSessions.append(updatedSession)
        isBatchingSaves = false
        saveData()

        return WalkSessionStorageResult(
            savedSession: updatedSession,
            dailyGoalTreatsEarned: dailyGoalTreatsEarned,
            weeklyChallengeChanges: weeklyChanges
        )
    }

    // 检查今天是否已经签到
    private var hasSignedInToday: Bool {
        let calendar = Calendar.current
        if let lastDate = user.lastSignInDate {
            let lastSignIn = calendar.startOfDay(for: lastDate)
            let today = calendar.startOfDay(for: Date())
            return lastSignIn == today
        }
        return false
    }

    // MARK: - Goal Check

    func updateWalkSession(_ session: WalkSession) {
        if let index = walkSessions.firstIndex(where: { $0.id == session.id }) {
            walkSessions[index] = session
            saveData()
        }
    }

    // MARK: - Shop Operations

    func purchaseItem(_ itemId: String, price: Int) -> Bool {
        guard subtractCoins(price) else { return false }
        purchasedItems.insert(itemId)
        saveData()
        return true
    }

    func equipItem(_ itemId: String) {
        equippedItems.insert(itemId)
        saveData()
    }

    func unequipItem(_ itemId: String) {
        equippedItems.remove(itemId)
        saveData()
    }

    func isItemPurchased(_ itemId: String) -> Bool {
        return purchasedItems.contains(itemId)
    }

    func isItemEquipped(_ itemId: String) -> Bool {
        return equippedItems.contains(itemId)
    }
}
