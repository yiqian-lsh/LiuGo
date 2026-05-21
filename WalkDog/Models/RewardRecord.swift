import Foundation

struct RewardRecord: Codable, Identifiable {
    enum RewardKind: String, Codable, CaseIterable {
        case coin
        case treat

        var unit: String {
            switch self {
            case .coin: return "金币"
            case .treat: return "零食"
            }
        }

        var iconName: String {
            switch self {
            case .coin: return "emoji_coin"
            case .treat: return "emoji_treat"
            }
        }
    }

    enum RewardSource: String, Codable, CaseIterable {
        case walkMilestone
        case dailyTask
        case weeklyChallenge
        case signIn
        case gacha
        case shop
        case exchange
        case feeding
        case system

        var label: String {
            switch self {
            case .walkMilestone: return "遛狗"
            case .dailyTask: return "每日任务"
            case .weeklyChallenge: return "周挑战"
            case .signIn: return "签到"
            case .gacha: return "扭蛋"
            case .shop: return "商店"
            case .exchange: return "兑换"
            case .feeding: return "喂食"
            case .system: return "系统"
            }
        }
    }

    let id: UUID
    let date: Date
    let kind: RewardKind
    let amount: Int
    let source: RewardSource
    let title: String
    let detail: String
    let contextID: String?

    init(
        id: UUID = UUID(),
        date: Date = Date(),
        kind: RewardKind,
        amount: Int,
        source: RewardSource,
        title: String,
        detail: String = "",
        contextID: String? = nil
    ) {
        self.id = id
        self.date = date
        self.kind = kind
        self.amount = amount
        self.source = source
        self.title = title
        self.detail = detail
        self.contextID = contextID
    }
}
