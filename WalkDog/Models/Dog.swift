import Foundation

// MARK: - Dog Mood
enum DogMood: String, Codable, CaseIterable {
    case normal = "normal"        // 正常行走
    case sniffing = "sniffing"    // 闻嗅（停下）
    case running = "running"      // 奔跑
    case pooping = "pooping"      // 大便（静止30秒+）
    case eating = "eating"        // 进食（投喂）
    
    var emoji: String {
        switch self {
        case .normal: return "🐕"
        case .sniffing: return "🐕‍🦺"
        case .running: return "🏃"
        case .pooping: return "💩"
        case .eating: return "🍖"
        }
    }
    
    var description: String {
        switch self {
        case .normal: return "开心散步中..."
        case .sniffing: return "闻闻嗅嗅~"
        case .running: return "撒欢奔跑！"
        case .pooping: return "解决大事中..."
        case .eating: return "吃得真香！"
        }
    }
}

// MARK: - Dog Rank
enum DogRank: String, Codable, CaseIterable {
    case small = "慵懒"
    case medium = "日常"
    case large = "活力"
    case unique = "硬核"
    
    var description: String {
        switch self {
        case .small: return "单次目标 1km 内"
        case .medium: return "单次目标 1km"
        case .large: return "单次目标 2km"
        case .unique: return "单次目标 3km"
        }
    }
    
    var pickerLabel: String {
        return "\(rawValue)  |  \(description)"
    }
}

// MARK: - Dog Intensity
enum DogIntensity: String, Codable, CaseIterable {
    case one = "1"
    case two = "2"
    case three = "3"
    case threePlus = "3+"
    
    var description: String {
        switch self {
        case .one: return "每日 1 次提醒"
        case .two: return "每日 2 次提醒"
        case .three: return "每日 3 次提醒"
        case .threePlus: return "自定义提醒"
        }
    }
    
    var pickerLabel: String {
        return "\(rawValue)  |  \(description)"
    }

    /// 转换为数字值（3+ 返回 3）
    var intValue: Int {
        switch self {
        case .one: return 1
        case .two: return 2
        case .three: return 3
        case .threePlus: return 3
        }
    }
}

// MARK: - Dog
struct Dog: Codable {
    var name: String
    var mood: DogMood
    var lastFedTime: Date?
    var outfit: String?
    var rank: DogRank
    var isFostering: Bool
    var intensity: DogIntensity
    
    static let `default` = Dog(
        name: "Lucky",
        mood: .normal,
        lastFedTime: nil,
        outfit: nil,
        rank: .small,
        isFostering: false,
        intensity: .one
    )
}

// MARK: - Dog Activity State
enum DogActivityState {
    case idle
    case walking
    case running
    case stopped
    
    // 静止超过30秒
    case pooping
}
