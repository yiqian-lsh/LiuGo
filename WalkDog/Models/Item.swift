import Foundation

// MARK: - Item Rarity
enum ItemRarity: String, Codable, CaseIterable {
    case common = "普通"
    case rare = "稀有"
    case epic = "史诗"
    case legendary = "传说"
    
    var color: String {
        switch self {
        case .common: return "999999"
        case .rare: return "4A90D9"
        case .epic: return "9B59B6"
        case .legendary: return "FFD700"
        }
    }
    
    var label: String {
        self.rawValue
    }
    
    /// 稀有度对应星级数量
    var starCount: Int {
        switch self {
        case .common: return 1
        case .rare: return 2
        case .epic: return 3
        case .legendary: return 4
        }
    }
}

// MARK: - Item Category
enum ItemCategory: String, Codable, CaseIterable {
    case outfit = "装扮"
    case prop = "道具"
}

// MARK: - Item Type
enum ItemType: String, Codable {
    // 装扮类
    case headwear = "headwear"      // 头饰
    case eyewear = "eyewear"        // 眼镜/墨镜
    case necklace = "necklace"      // 项链/颈饰
    case earring = "earring"        // 耳饰
    
    // 道具类
    case excuseNote = "excuse_note"  // 请假条
    case treatPack = "treat_pack"    // 零食包
}

// MARK: - Shop Item
struct ShopItem: Codable, Identifiable {
    let id: String
    let name: String
    let description: String
    let category: ItemCategory
    let type: ItemType
    let rarity: ItemRarity
    let price: Int
    var isPurchased: Bool
    var isEquipped: Bool
    
    // 装扮类物品
    static let outfits: [ShopItem] = [
        // ⭐ 普通
        ShopItem(id: "eyewear_sunglasses",    name: "墨镜",       description: "一戴上就有点酷",         category: .outfit, type: .eyewear,  rarity: .common,    price: 20, isPurchased: false, isEquipped: false),
        ShopItem(id: "eyewear_glasses",       name: "眼镜",       description: "乖巧聪明的小圆眼镜",     category: .outfit, type: .eyewear,  rarity: .common,    price: 25, isPurchased: false, isEquipped: false),
        // ⭐⭐ 稀有
        ShopItem(id: "earring_pearl",         name: "珍珠耳环",   description: "轻轻一晃就很优雅",       category: .outfit, type: .earring,  rarity: .rare,      price: 60, isPurchased: false, isEquipped: false),
        ShopItem(id: "headwear_van_gogh",     name: "梵高",       description: "绷带耳朵旁的蓝帽围巾",   category: .outfit, type: .headwear, rarity: .rare,      price: 70, isPurchased: false, isEquipped: false),
        ShopItem(id: "headwear_dante",        name: "但丁",       description: "戴上月桂冠，走进诗里",   category: .outfit, type: .headwear, rarity: .rare,      price: 70, isPurchased: false, isEquipped: false),
        ShopItem(id: "headwear_raphael",      name: "拉斐尔",     description: "画家帽下的温柔凝视",     category: .outfit, type: .headwear, rarity: .rare,      price: 80, isPurchased: false, isEquipped: false),
        ShopItem(id: "headwear_picasso",      name: "毕加索",     description: "红色贝雷帽里的蓝色灵感", category: .outfit, type: .headwear, rarity: .rare,      price: 100, isPurchased: false, isEquipped: false),
        // ⭐⭐⭐ 史诗
        ShopItem(id: "headwear_frida",        name: "弗里达",     description: "花冠与眉眼，热烈盛开",   category: .outfit, type: .headwear, rarity: .epic,      price: 450, isPurchased: false, isEquipped: false),
        ShopItem(id: "headwear_son_of_man",   name: "人类之子",   description: "圆顶礼帽前的神秘苹果",   category: .outfit, type: .headwear, rarity: .epic,      price: 550, isPurchased: false, isEquipped: false),
        ShopItem(id: "headwear_venus",        name: "维纳斯",     description: "贝壳海风里的古典柔光",   category: .outfit, type: .headwear, rarity: .epic,      price: 650, isPurchased: false, isEquipped: false),
        // ⭐⭐⭐⭐ 传说
        ShopItem(id: "necklace_melting_clock", name: "记忆的永恒", description: "把柔软时钟挂在头顶",     category: .outfit, type: .necklace, rarity: .legendary, price: 800, isPurchased: false, isEquipped: false),
        ShopItem(id: "headwear_straw_hat",    name: "星空草帽",   description: "把星空轻轻戴在头顶",     category: .outfit, type: .headwear, rarity: .legendary, price: 1000, isPurchased: false, isEquipped: false),
    ]
    
    // 道具类物品
    static let props: [ShopItem] = [
        ShopItem(id: "excuse_note_001", name: "请假条", description: "防止签到中断（消耗1天）", category: .prop, type: .excuseNote, rarity: .common, price: 5, isPurchased: false, isEquipped: false),
        ShopItem(id: "treat_pack_001", name: "零食包", description: "内含 5 个零食", category: .prop, type: .treatPack, rarity: .common, price: 5, isPurchased: false, isEquipped: false),
        ShopItem(id: "excuse_note_5", name: "长期假条", description: "防止1周签到中断", category: .prop, type: .excuseNote, rarity: .rare, price: 30, isPurchased: false, isEquipped: false),
    ]
    
    /// 商店卡片中展示的图标名称
    var imageName: String {
        switch id {
        case "headwear_dante": return "shop_dante"
        case "headwear_raphael": return "shop_raphael"
        case "headwear_frida": return "shop_frida"
        case "headwear_son_of_man": return "shop_son_of_man"
        case "headwear_venus": return "shop_venus"
        case "headwear_picasso": return "shop_picasso"
        case "headwear_van_gogh": return "shop_van_gogh"
        case "headwear_straw_hat": return "shop_straw_hat"
        case "eyewear_sunglasses": return "shop_sunglasses"
        case "eyewear_glasses": return "shop_glasses"
        case "earring_pearl": return "shop_pearl_earring"
        case "necklace_melting_clock": return "shop_persistence"
        case "excuse_note_001": return "shop_excuse_note"
        case "treat_pack_001": return "shop_treat_pack"
        case "excuse_note_5": return "shop_excuse_note_5"
        default: return ""
        }
    }
    
    /// 主页狗狗上叠加显示的装扮素材名称
    var outfitImageName: String {
        switch id {
        case "eyewear_sunglasses":     return "outfit_sunglasses"
        case "eyewear_glasses":        return "outfit_glasses"
        case "earring_pearl":          return "outfit_pearl_earring"
        case "headwear_dante":         return "outfit_dante"
        case "headwear_raphael":       return "outfit_raphael"
        case "headwear_straw_hat":     return "outfit_straw_hat"
        case "headwear_frida":         return "outfit_frida"
        case "headwear_son_of_man":    return "outfit_son_of_man"
        case "headwear_venus":         return "outfit_venus"
        case "headwear_picasso":       return "outfit_picasso"
        case "headwear_van_gogh":      return "outfit_van_gogh"
        case "necklace_melting_clock": return "outfit_persistence"
        default: return ""
        }
    }
    
    /// 装备后主页背景图片名称（仅史诗/传说）
    var backgroundImageName: String? {
        switch id {
        case "headwear_frida":         return "bg_frida"
        case "headwear_son_of_man":    return "bg_son_of_man"
        case "headwear_venus":         return "bg_venus"
        case "headwear_van_gogh":      return nil
        case "headwear_straw_hat":     return "bg_starry_sky"
        case "necklace_melting_clock": return "bg_melting_clock"
        default: return nil
        }
    }
}
