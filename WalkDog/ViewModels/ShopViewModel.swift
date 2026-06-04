import Foundation
import Combine

// MARK: - Gacha Result
struct GachaResult {
    let message: String
    let iconName: String   // 奖励图标 asset name
    let isJackpot: Bool    // 是否大奖（触发更强庆祝效果）
}

enum GachaRewardKind: String, Identifiable {
    case coinSmall
    case coinMedium
    case excuseNote
    case coinLarge
    case rareOutfit
    
    var id: String { rawValue }
}

struct GachaRewardTier: Identifiable {
    let kind: GachaRewardKind
    let chance: Int
    let title: String
    let detail: String
    let iconName: String
    
    var id: String { kind.id }
    
    var chanceText: String {
        chance > 0 ? "\(chance)%" : "已抽完"
    }
}

// MARK: - Shop ViewModel
class ShopViewModel: ObservableObject {
    @Published var outfits: [ShopItem] = ShopItem.outfits
    @Published var props: [ShopItem] = ShopItem.props
    @Published var coins: Int = 0
    @Published var treats: Int = 0

    private let storage = StorageService.shared
    
    private static let baseGachaTiers: [GachaRewardTier] = [
        GachaRewardTier(kind: .coinSmall, chance: 50, title: "便便金币", detail: "1-3 枚", iconName: "emoji_coin"),
        GachaRewardTier(kind: .coinMedium, chance: 35, title: "便便金币", detail: "4-8 枚", iconName: "emoji_coin"),
        GachaRewardTier(kind: .excuseNote, chance: 9, title: "请假条", detail: "1-3 张", iconName: "shop_excuse_note"),
        GachaRewardTier(kind: .coinLarge, chance: 5, title: "便便金币大奖", detail: "30-50 枚", iconName: "emoji_coin"),
        GachaRewardTier(kind: .rareOutfit, chance: 1, title: "稀有装扮", detail: "随机获得", iconName: "DogHead")
    ]

    init() {
        refresh()
    }

    // MARK: - Refresh

    func refresh() {
        coins = storage.user.coins
        treats = storage.user.treats
        updateItemStates()
    }

    private func updateItemStates() {
        outfits = ShopItem.outfits.map { item in
            var updated = item
            updated.isPurchased = storage.isItemPurchased(item.id)
            updated.isEquipped = storage.isItemEquipped(item.id)
            return updated
        }

        props = ShopItem.props.map { item in
            var updated = item
            // 道具不记录已购买状态,每次都显示可购买
            updated.isPurchased = false
            updated.isEquipped = false
            return updated
        }
    }

    // MARK: - Purchase

    func purchase(_ item: ShopItem) -> Bool {
        if item.category == .prop {
            // 道具:消耗品,只扣钱不标记已购买（可重复购买）
            
            // 请假条上限检查（扣款前）
            if item.type == .excuseNote {
                let amount = item.id == "excuse_note_5" ? 7 : 1
                guard storage.user.excuseNotes + amount <= 30 else { return false }
            }
            
            guard storage.subtractCoins(item.price) else { return false }

            switch item.type {
            case .treatPack:
                storage.addTreats(
                    5,
                    source: .shop,
                    title: "商店购买",
                    detail: "零食包",
                    contextID: nil
                )
            case .excuseNote:
                let amount = item.id == "excuse_note_5" ? 7 : 1
                storage.user.excuseNotes += amount
                if item.id == "excuse_note_5" {
                    storage.equipItem(item.id)
                }
            default:
                break
            }
            
            storage.saveData()
            refresh()
            return true
        }

        // 装扮:标记已购买
        guard storage.purchaseItem(item.id, price: item.price) else { return false }
        refresh()
        return true
    }

    // MARK: - Equip/Unequip

    func toggleEquip(_ item: ShopItem) {
        guard storage.isItemPurchased(item.id) else { return }

        if storage.isItemEquipped(item.id) {
            storage.unequipItem(item.id)
        } else {
            // 卸下所有已装备的装扮,再装备新的
            for equippedId in storage.equippedItems {
                storage.unequipItem(equippedId)
            }
            storage.equipItem(item.id)
        }

        refresh()
    }

    // MARK: - Exchange

    /// 用5个零食兑换1个便便金币
    func exchangeTreatsForCoins() -> Bool {
        return storage.convertTreatsToCoins(5)
    }

    // MARK: - Gacha (零食抽奖)

    func dailyGachaRemaining() -> Int {
        storage.dailyGachaRemaining()
    }
    
    func gachaTipItems() -> [GachaRewardTier] {
        activeGachaTiers(includeUnavailableRareOutfit: true)
    }
    
    /// 每日第一次免费，之后10零食抽一次；nil=失败
    func gacha() -> GachaResult? {
        guard storage.dailyGachaRemaining() > 0 else { return nil }
        let isFreeDailyDraw = storage.user.dailyGachaCount == 0
        if !isFreeDailyDraw {
            guard storage.subtractTreats(10) else { return nil }
        }

        storage.recordGacha()

        let tiers = activeGachaTiers(includeUnavailableRareOutfit: false)
        let roll = Int.random(in: 0..<100)
        var cursor = 0
        
        for tier in tiers {
            let upperBound = cursor + tier.chance
            if roll < upperBound {
                return grantGachaReward(for: tier.kind)
            }
            cursor = upperBound
        }
        
        return grantGachaReward(for: .excuseNote)
    }
    
    private func activeGachaTiers(includeUnavailableRareOutfit: Bool) -> [GachaRewardTier] {
        let rareOutfitChance = Self.baseGachaTiers.first { $0.kind == .rareOutfit }?.chance ?? 0
        let hasRareOutfits = !availableRareOutfits().isEmpty
        
        if hasRareOutfits {
            return Self.baseGachaTiers
        }
        
        return Self.baseGachaTiers.compactMap { tier in
            if tier.kind == .rareOutfit {
                guard includeUnavailableRareOutfit else { return nil }
                return GachaRewardTier(
                    kind: .rareOutfit,
                    chance: 0,
                    title: tier.title,
                    detail: "已全部获得",
                    iconName: tier.iconName
                )
            }
            
            if tier.kind == .excuseNote {
                return GachaRewardTier(
                    kind: .excuseNote,
                    chance: tier.chance + rareOutfitChance,
                    title: tier.title,
                    detail: tier.detail,
                    iconName: tier.iconName
                )
            }
            
            return tier
        }
    }
    
    private func availableRareOutfits() -> [ShopItem] {
        ShopItem.outfits.filter { $0.rarity == .rare && !storage.isItemPurchased($0.id) }
    }
    
    private func grantGachaReward(for kind: GachaRewardKind) -> GachaResult {
        switch kind {
        case .coinSmall:
            let reward = Int.random(in: 1...3)
            storage.addCoins(
                reward,
                source: .gacha,
                title: "扭蛋奖励",
                detail: "普通金币奖励",
                contextID: nil
            )
            refresh()
            return GachaResult(message: "获得 \(reward) 金币", iconName: "emoji_coin", isJackpot: false)

        case .coinMedium:
            let reward = Int.random(in: 4...8)
            storage.addCoins(
                reward,
                source: .gacha,
                title: "扭蛋奖励",
                detail: "进阶金币奖励",
                contextID: nil
            )
            refresh()
            return GachaResult(message: "获得 \(reward) 金币", iconName: "emoji_coin", isJackpot: false)

        case .excuseNote:
            let reward = Int.random(in: 1...3)
            return addExcuseNotesReward(reward)

        case .coinLarge:
            let reward = Int.random(in: 30...50)
            storage.addCoins(
                reward,
                source: .gacha,
                title: "扭蛋大奖",
                detail: "超级幸运金币",
                contextID: nil
            )
            refresh()
            return GachaResult(message: "超级幸运！获得 \(reward) 金币", iconName: "emoji_coin", isJackpot: true)

        case .rareOutfit:
            if let outfit = availableRareOutfits().randomElement() {
                _ = storage.purchaseItem(outfit.id, price: 0)
                refresh()
                return GachaResult(message: "抽中装扮「\(outfit.name)」", iconName: outfit.imageName.isEmpty ? "emoji_treat" : outfit.imageName, isJackpot: true)
            }
            
            let reward = Int.random(in: 1...3)
            return addExcuseNotesReward(reward)
        }
    }

    // MARK: - Excuse Notes Overflow Handler

    /// 发放请假条奖励（自动处理溢出→零食）
    private func addExcuseNotesReward(_ reward: Int) -> GachaResult {
        let newTotal = storage.user.excuseNotes + reward
        if newTotal > 30 {
            let overflow = newTotal - 30
            let added = reward - overflow
            if added > 0 {
                storage.user.excuseNotes = 30
                storage.addTreats(
                    overflow * 3,
                    source: .gacha,
                    title: "扭蛋奖励",
                    detail: "请假条已满，溢出自动兑换",
                    contextID: nil
                )
                storage.saveData()
                refresh()
                return GachaResult(message: "请假条已满！获得 \(added) 张请假条 + \(overflow * 3) 零食", iconName: "shop_excuse_note", isJackpot: false)
            } else {
                // 全部溢出，仅给零食
                storage.addTreats(
                    overflow * 3,
                    source: .gacha,
                    title: "扭蛋奖励",
                    detail: "请假条已满，自动兑换",
                    contextID: nil
                )
                storage.saveData()
                refresh()
                return GachaResult(message: "请假条已满！自动兑换 \(overflow * 3) 零食", iconName: "shop_excuse_note", isJackpot: false)
            }
        }
        storage.user.excuseNotes = newTotal
        storage.saveData()
        refresh()
        return GachaResult(message: "幸运！获得 \(reward) 张请假条", iconName: "shop_excuse_note", isJackpot: false)
    }
}
