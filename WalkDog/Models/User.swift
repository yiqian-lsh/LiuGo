import Foundation

// MARK: - Daily Task
struct DailyTask: Codable, Identifiable {
    let id: String
    let description: String
    let coinReward: Int
    let type: TaskType
    var isCompleted: Bool = false

    enum TaskType: String, Codable {
        case signIn         // 完成签到
        case walkOnce        // 遛狗1次
        case walkTwice       // 遛狗2次
        case walk1km         // 遛狗1km+
        case walk1_5km       // 遛狗1.5km+
        case walk2km         // 遛狗2km+
        case feed2Times      // 喂零食2次
        case feed3Times      // 喂零食3次
        case feed5Times      // 喂零食5次
        case walk10Min       // 遛狗10分钟+
        case walk20Min       // 遛狗20分钟+
        case walk30Min       // 遛狗30分钟+
    }

    enum TaskCategory: String, CaseIterable {
        case basic    // 基础（签到/遛狗次数）
        case distance // 距离
        case feeding  // 喂食
        case duration // 时长
    }

    /// 分类 → 任务池
    static let pools: [TaskCategory: [(type: TaskType, description: String, coinReward: Int)]] = [
        .basic: [
            (.signIn,     "完成签到任务", 2),
            (.walkOnce,   "遛狗 1 次",   3),
            (.walkTwice,  "遛狗 2 次",   5),
        ],
        .distance: [
            (.walk1km,    "遛狗 1km+",   3),
            (.walk1_5km,  "遛狗 1.5km+", 4),
            (.walk2km,    "遛狗 2km+",   5),
        ],
        .feeding: [
            (.feed2Times, "喂零食 2 次",  1),
            (.feed3Times, "喂零食 3 次",  1),
            (.feed5Times, "喂零食 5 次",  2),
        ],
        .duration: [
            (.walk10Min,  "遛狗 10 分钟+",  2),
            (.walk20Min,  "遛狗 20 分钟+",  3),
            (.walk30Min,  "遛狗 30 分钟+",  5),
        ],
    ]
}

// MARK: - Weekly Challenge
struct WeeklyChallenge: Codable, Identifiable {
    let id: String
    let description: String
    let coinReward: Int
    let type: ChallengeType
    let target: Int
    var progress: Int = 0
    var isClaimed: Bool = false

    enum ChallengeType: String, Codable {
        case walkCount      // 本周遛狗N次
        case signInStreak   // 本周连续签到
        case totalDistance  // 本周总距离
        case totalDuration  // 本周总时长
    }

    enum ChallengeCategory: String, CaseIterable {
        case walkCount      // 次数
        case mixed          // 混合（签到/时长）
        case totalDistance  // 距离
    }

    var isCompleted: Bool { progress >= target }

    /// 分类 → 任务池
    static let categoryPools: [ChallengeCategory: [(id: String, type: ChallengeType, description: String, target: Int, coinReward: Int)]] = [
        .walkCount: [
            ("wc_walk7",   .walkCount,     "本周遛狗 7 次",    7,  20),
            ("wc_walk10",  .walkCount,     "本周遛狗 10 次",   10, 20),
            ("wc_walk14",  .walkCount,     "本周遛狗 14 次",   14, 30),
        ],
        .mixed: [
            ("wc_sign7",   .signInStreak,  "本周连续签到 7 天",  7,   20),
            ("wc_time3h",  .totalDuration, "本周遛狗时长 3 小时", 180, 20),
            ("wc_time5h",  .totalDuration, "本周遛狗时长 5 小时", 300, 50),
        ],
        .totalDistance: [
            ("wc_dist10",  .totalDistance,  "本周总距离 10km",  10, 30),
            ("wc_dist15",  .totalDistance,  "本周总距离 15km",  15, 30),
            ("wc_dist20",  .totalDistance,  "本周总距离 20km",  20, 50),
        ],
    ]
}

struct WeeklyChallengeProgressChange: Identifiable {
    let id: String
    let description: String
    let coinReward: Int
    let target: Int
    let previousProgress: Int
    let currentProgress: Int
    let isClaimed: Bool

    var progressIncreased: Bool {
        currentProgress > previousProgress
    }

    var isCompleted: Bool {
        currentProgress >= target
    }
}

// MARK: - User
struct User: Codable {
    var coins: Int = 0           // 便便金币
    var treats: Int = 0          // 零食
    var streakDays: Int = 0      // 连续签到天数
    var lastSignInDate: Date?
    var tasksCompletedToday: Int = 0
    var dailyTaskGoal: Int = 1   // 每日遛狗次数 (1-3)
    var lastTaskResetDate: Date? // 上次任务重置日期（用于每天清零今日完成）
    var signInHistory: [Date] = []
    var claimedMilestoneDays: [Int] = []  // 已领取签到里程碑的天数记录

    // 提醒时间 (小时, 0-23) - 支持多个提醒
    var reminderHours: [Int] = [9]
    var reminderMinutes: [Int] = [0]
    var walkReminderEnabled: Bool = true

    var hasFedToday: Bool = false  // 今日是否已喂饱（喂5次后标记，遛狗后清除）
    var dailyFeedCount: Int = 0    // 今日喂食次数（用于每日任务判定）
    var hasPendingPoopCoin: Bool = false

    // 获取提醒次数
    var reminderCount: Int {
        return reminderHours.count
    }

    // 每日随机任务（每天刷新3个）
    var dailyTasks: [DailyTask] = []
    var dailyTasksDate: Date?  // 上次刷新任务的日期

    // 周挑战（每周一刷新）
    var weeklyChallenges: [WeeklyChallenge] = []
    var weeklyChallengesDate: Date?  // 上次刷新周挑战的日期

    // 每日扭蛋次数限制
    var dailyGachaCount: Int = 0
    var dailyGachaDate: Date?

    // 请假条数量（补签卡，断签时自动消耗）
    var excuseNotes: Int = 0

    // 历史总览（跨设备同步，WalkSessions 不同步 iCloud）
    var totalWalks: Int = 0
    var totalDistance: Double = 0  // 米
    var totalDuration: TimeInterval = 0  // 秒

    static let `default` = User()

    // 自定义解码：缺失字段使用默认值，防止新增字段导致旧数据解码失败
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        coins = try container.decodeIfPresent(Int.self, forKey: .coins) ?? 0
        treats = try container.decodeIfPresent(Int.self, forKey: .treats) ?? 0
        streakDays = try container.decodeIfPresent(Int.self, forKey: .streakDays) ?? 0
        lastSignInDate = try container.decodeIfPresent(Date.self, forKey: .lastSignInDate)
        tasksCompletedToday = try container.decodeIfPresent(Int.self, forKey: .tasksCompletedToday) ?? 0
        dailyTaskGoal = try container.decodeIfPresent(Int.self, forKey: .dailyTaskGoal) ?? 1
        lastTaskResetDate = try container.decodeIfPresent(Date.self, forKey: .lastTaskResetDate)
        signInHistory = try container.decodeIfPresent([Date].self, forKey: .signInHistory) ?? []
        claimedMilestoneDays = try container.decodeIfPresent([Int].self, forKey: .claimedMilestoneDays) ?? []
        reminderHours = try container.decodeIfPresent([Int].self, forKey: .reminderHours) ?? [9]
        reminderMinutes = try container.decodeIfPresent([Int].self, forKey: .reminderMinutes) ?? [0]
        walkReminderEnabled = try container.decodeIfPresent(Bool.self, forKey: .walkReminderEnabled) ?? true
        hasFedToday = try container.decodeIfPresent(Bool.self, forKey: .hasFedToday) ?? false
        dailyFeedCount = try container.decodeIfPresent(Int.self, forKey: .dailyFeedCount) ?? 0
        hasPendingPoopCoin = try container.decodeIfPresent(Bool.self, forKey: .hasPendingPoopCoin) ?? false
        dailyTasks = try container.decodeIfPresent([DailyTask].self, forKey: .dailyTasks) ?? []
        dailyTasksDate = try container.decodeIfPresent(Date.self, forKey: .dailyTasksDate)
        weeklyChallenges = try container.decodeIfPresent([WeeklyChallenge].self, forKey: .weeklyChallenges) ?? []
        weeklyChallengesDate = try container.decodeIfPresent(Date.self, forKey: .weeklyChallengesDate)
        dailyGachaCount = try container.decodeIfPresent(Int.self, forKey: .dailyGachaCount) ?? 0
        dailyGachaDate = try container.decodeIfPresent(Date.self, forKey: .dailyGachaDate)
        excuseNotes = try container.decodeIfPresent(Int.self, forKey: .excuseNotes) ?? 0
        totalWalks = try container.decodeIfPresent(Int.self, forKey: .totalWalks) ?? 0
        totalDistance = try container.decodeIfPresent(Double.self, forKey: .totalDistance) ?? 0
        totalDuration = try container.decodeIfPresent(TimeInterval.self, forKey: .totalDuration) ?? 0
    }

    init() {}
}

// MARK: - Sign-in Milestone
struct SignInMilestone {
    let days: Int
    let coinReward: Int

    static let milestones: [SignInMilestone] = [
        SignInMilestone(days: 1, coinReward: 3),
        SignInMilestone(days: 3, coinReward: 10),
        SignInMilestone(days: 7, coinReward: 20),
        SignInMilestone(days: 14, coinReward: 40),
        SignInMilestone(days: 30, coinReward: 80),
        SignInMilestone(days: 60, coinReward: 150),
        SignInMilestone(days: 100, coinReward: 300),
        SignInMilestone(days: 365, coinReward: 1000),
    ]

    static func reward(for streakDays: Int) -> Int {
        for milestone in milestones {
            if streakDays == milestone.days {
                return milestone.coinReward
            }
        }
        return 0 // 没有达到节点
    }
}
