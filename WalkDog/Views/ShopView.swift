import SwiftUI

struct ShopView: View {
    @EnvironmentObject var shopVM: ShopViewModel
    @Environment(\.dismiss) var dismiss
    
    @State private var selectedTab = 0
    @State private var selectedItem: ShopItem? = nil
    @State private var showPurchaseAlert = false
    @State private var purchaseResultMessage = ""
    
    // 扭蛋结果弹窗
    @State private var showGachaResult = false
    @State private var gachaResult: GachaResult? = nil
    @State private var isGachaRolling = false
    @State private var shakeOffset: CGFloat = 0
    @State private var shakeTimer: Timer?
    @State private var gachaButtonRotation: Double = 0
    // 概率说明弹窗
    @State private var showTipPopup = false
    // 庆祝动画
    @State private var celebrationParticles: [(id: Int, pos: CGPoint, opacity: Double, color: Color, size: CGFloat)] = []
    @State private var celebrationConfetti: [(id: Int, x: CGFloat, y: CGFloat, rotation: Double, color: Color, size: CGSize, delay: Double)] = []
    @State private var celebrationBurstScale: CGFloat = 0
    @State private var celebrationBurstOpacity: Double = 0
    
    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                // 货币显示
                currencyBar
                
                // Tab 选择
                Picker("类别", selection: $selectedTab) {
                    Text("装扮").tag(0)
                    Text("道具").tag(1)
                    Text("扭蛋").tag(2)
                }
                .pickerStyle(.segmented)
                .padding()
                
                // 商品列表
                if selectedTab == 0 {
                    outfitsList
                } else if selectedTab == 1 {
                    propsList
                } else {
                    gachaView
                }
            }
            .navigationTitle("商店")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("完成") { dismiss() }
                }
            }
            .alert(purchaseResultMessage, isPresented: $showPurchaseAlert) {
                Button("确定", role: .cancel) {
                    shopVM.refresh()
                }
            }
        }
        // 扭蛋结果弹窗
        .overlay {
            if showGachaResult, let result = gachaResult {
                gachaResultPopup(result: result)
            }
        }
        // 概率说明弹窗
        .overlay {
            if showTipPopup {
                tipPopupView
            }
        }
        .onAppear {
            shopVM.refresh()
        }
        // 购买确认弹窗
        .overlay {
            if let item = selectedItem {
                purchaseOverlay(item: item)
            }
        }
    }
    
    // MARK: - Currency Bar
    
    private var currencyBar: some View {
        HStack {
            HStack(spacing: 4) {
                Image("emoji_coin")
                    .resizable()
                    .frame(width: 22, height: 22)
                Text("\(shopVM.coins)")
                    .dymonFont(size: 16, weight: .bold)
            }
            
            Spacer()
            
            HStack(spacing: 4) {
                Image("emoji_treat")
                    .resizable()
                    .frame(width: 22, height: 22)
                Text("\(shopVM.treats)")
                    .dymonFont(size: 16, weight: .bold)
            }
        }
        .padding()
        .background(Color.gray.opacity(0.1))
    }
    
    // MARK: - Outfits List
    
    private var outfitsList: some View {
        ScrollView {
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 16) {
                ForEach(shopVM.outfits) { item in
                    ShopItemCard(item: item) {
                        if item.isPurchased {
                            shopVM.toggleEquip(item)
                        } else {
                            selectedItem = item
                        }
                    }
                }
            }
            .padding()
        }
    }
    
    // MARK: - Props List
    
    private var propsList: some View {
        ScrollView {
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 16) {
                ForEach(shopVM.props) { item in
                    ShopItemCard(item: item) {
                        if !item.isPurchased {
                            selectedItem = item
                        }
                    }
                }
            }
            .padding()
        }
    }
    
    // MARK: - Gacha (扭蛋机)
    
    private var gachaView: some View {
        let remaining = shopVM.dailyGachaRemaining()
        let isFirstDrawFree = StorageService.shared.user.dailyGachaCount == 0
        
        return ZStack {
            // 主视觉：扭蛋机图片（滚动中震动效果）
            Image("gacha_machine")
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(maxWidth: .infinity)
                .offset(x: shakeOffset)
            
            // 按钮区域（底部偏上）
            VStack(spacing: 0) {
                Spacer()
                
                // 扭蛋按钮居中，提示按钮在右侧偏上
                ZStack {
                    Button {
                        handleGacha()
                    } label: {
                        ZStack {
                            Image("gacha_button")
                                .resizable()
                                .aspectRatio(contentMode: .fit)
                                .frame(width: 180)

                            if isFirstDrawFree {
                                Text("首抽免费")
                                    .dymonFont(size: 13, weight: .bold)
                                    .foregroundColor(Color(hex: "414625"))
                                    .padding(.horizontal, 11)
                                    .padding(.vertical, 4)
                                    .background(Color(hex: "d5ec26"))
                                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                                            .stroke(Color.white, lineWidth: 2)
                                    )
                                    .shadow(color: Color(hex: "414625").opacity(0.18), radius: 4, y: 1)
                                    .rotationEffect(.degrees(-3))
                                    .offset(y: 18)
                            }
                        }
                    }
                    .disabled(isGachaRolling)
                    .rotationEffect(.degrees(gachaButtonRotation))
                    
                    // 提示按钮（右侧 + 向上30pt）
                    Button {
                        showTipPopup = true
                    } label: {
                        Image("gacha_tip_button")
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .frame(width: 40)
                    }
                    .disabled(isGachaRolling)
                    .offset(x: 130, y: -20)
                }
                .padding(.bottom, 50)
                
                // 剩余次数 / 扭蛋中状态
                if isGachaRolling {
                    Text("扭蛋中…")
                        .dymonFont(size: 16, weight: .bold)
                        .foregroundColor(Color(hex: "f5a623"))
                        .offset(y: -40)
                        .padding(.bottom, 10)
                } else {
                    Text(StorageService.shared.user.dailyGachaCount == 0 ? "今日首抽免费" : "今日剩余 \(remaining)/\(StorageService.maxDailyGacha) 次")
                        .dymonFont(size: 16, weight: .medium)
                        .foregroundColor(Color(hex: "262626"))
                        .offset(y: -40)
                        .padding(.bottom, 10)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.horizontal, 20)
        .padding(.top, 0)
    }
    
    private func handleGacha() {
        let remaining = shopVM.dailyGachaRemaining()
        guard remaining > 0 else { return }
        guard let result = shopVM.gacha() else { return }
        
        // 震动悬念阶段
        isGachaRolling = true
        gachaResult = result
        HapticManager.shared.light()
        startShakeAnimation()
        
        // 按钮快速旋转360度
        gachaButtonRotation = 0
        withAnimation(.easeInOut(duration: 1.0)) {
            gachaButtonRotation = 360
        }
        
        // 1.5 秒后揭晓结果
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            isGachaRolling = false
            stopShakeAnimation()
            gachaButtonRotation = 0
            HapticManager.shared.celebration()
            startCelebrationEffects()
            withAnimation(.easeOut(duration: 0.3)) {
                showGachaResult = true
            }
        }
    }
    
    // MARK: - Shake Animation
    
    private func startShakeAnimation() {
        shakeTimer?.invalidate()
        shakeTimer = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { _ in
            withAnimation(.linear(duration: 0.05)) {
                shakeOffset = CGFloat.random(in: -6...6)
            }
        }
    }
    
    private func stopShakeAnimation() {
        shakeTimer?.invalidate()
        shakeTimer = nil
        withAnimation(.spring(response: 0.3, dampingFraction: 0.5)) {
            shakeOffset = 0
        }
    }
    
    // MARK: - Tip Popup (概率说明)
    
    private var tipPopupView: some View {
        ZStack {
            Color.black.opacity(0.4)
                .ignoresSafeArea()
                .onTapGesture { showTipPopup = false }
            
            VStack(spacing: 17) {
                VStack(spacing: 6) {
                    Text("扭蛋中奖概览")
                        .dymonFont(size: 24, weight: .bold)
                        .foregroundColor(Color(hex: "1a1a1a"))
                    
                    Text("每次消耗 10 个零食")
                        .dymonFont(size: 16, weight: .medium)
                        .foregroundColor(.gray)
                }
                
                VStack(spacing: 8) {
                    ForEach(shopVM.gachaTipItems()) { item in
                        tipRow(item)
                    }
                }
                
                Button {
                    showTipPopup = false
                } label: {
                    Text("知道了")
                        .dymonFont(size: 18, weight: .bold)
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 13)
                        .background(Color.orange)
                        .cornerRadius(12)
                }
                .padding(.top, 2)
            }
            .padding(22)
            .background(Color.white)
            .cornerRadius(22)
            .shadow(color: .black.opacity(0.15), radius: 20, x: 0, y: 8)
            .padding(.horizontal, 34)
        }
        .transition(.opacity)
    }
    
    private func tipRow(_ item: GachaRewardTier) -> some View {
        let accent = gachaTipAccent(for: item.kind)
        
        return HStack(spacing: 12) {
            ZStack {
                Image(item.iconName)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: tipIconSize(for: item.iconName), height: tipIconSize(for: item.iconName))
            }
            .frame(width: 46, height: 46)
            
            VStack(alignment: .leading, spacing: 2) {
                Text(item.title)
                    .dymonFont(size: 16, weight: .bold)
                    .foregroundColor(Color(hex: "1a1a1a"))
                Text(item.detail)
                    .dymonFont(size: 13)
                    .foregroundColor(Color(hex: "666666"))
            }
            
            Spacer(minLength: 10)
            
            Text(item.chanceText)
                .dymonFont(size: 15, weight: .bold)
                .foregroundColor(accent)
                .frame(width: item.chance > 0 ? 50 : 62, height: 30)
                .background(accent.opacity(0.12))
                .cornerRadius(14)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(Color(hex: "fff7ea"))
        .cornerRadius(12)
    }
    
    private func gachaTipAccent(for kind: GachaRewardKind) -> Color {
        switch kind {
        case .coinSmall, .coinMedium:
            return Color(hex: "f5a623")
        case .excuseNote:
            return Color(hex: "5f7df2")
        case .coinLarge:
            return Color(hex: "ff7a3d")
        case .rareOutfit:
            return Color(hex: "8c65d3")
        }
    }
    
    private func tipIconSize(for iconName: String) -> CGFloat {
        switch iconName {
        case "emoji_coin":
            return 28
        case "shop_excuse_note":
            return 36
        case "DogHead":
            return 38
        default:
            return 32
        }
    }
    
    // MARK: - Gacha Result Popup (带庆祝特效)
    
    private func gachaResultPopup(result: GachaResult) -> some View {
        ZStack {
            Color.black.opacity(0.4)
                .ignoresSafeArea()
                .onTapGesture { dismissGachaResult() }
            
            ForEach(Array(celebrationConfetti.enumerated()), id: \.offset) { _, c in
                RoundedRectangle(cornerRadius: 2)
                    .fill(c.color)
                    .frame(width: c.size.width, height: c.size.height)
                    .rotationEffect(.degrees(c.rotation))
                    .position(x: c.x, y: c.y)
            }
            ForEach(Array(celebrationParticles.enumerated()), id: \.offset) { _, p in
                Circle()
                    .fill(p.color)
                    .frame(width: p.size, height: p.size)
                    .position(p.pos)
                    .opacity(p.opacity)
            }
            
            VStack(spacing: 17) {
                Image(result.iconName)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 112, height: 112)
                    .scaleEffect(celebrationBurstScale)
                    .opacity(celebrationBurstOpacity)
                    .padding(.top, 2)
                
                Text(result.isJackpot ? "🎉 恭喜！" : "扭蛋结果")
                    .dymonFont(size: 24, weight: .bold)
                    .foregroundColor(Color(hex: "1a1a1a"))
                
                Text(result.message)
                    .dymonFont(size: 16, weight: .medium)
                    .foregroundColor(.gray)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity)
                    .padding(12)
                    .background(Color(hex: "fff7ea"))
                    .cornerRadius(12)
                
                Button {
                    dismissGachaResult()
                } label: {
                    Text("太棒了")
                        .dymonFont(size: 18, weight: .bold)
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 13)
                        .background(result.isJackpot ? Color.orange : Color(hex: "f5a623"))
                        .cornerRadius(12)
                }
                .padding(.top, 6)
            }
            .padding(22)
            .background(Color.white)
            .cornerRadius(22)
            .shadow(color: .black.opacity(0.15), radius: 20, x: 0, y: 8)
            .padding(.horizontal, 34)
        }
        .transition(.opacity)
    }
    
    private func dismissGachaResult() {
        withAnimation(.easeOut(duration: 0.2)) {
            showGachaResult = false
        }
        gachaResult = nil
        celebrationParticles = []
        celebrationConfetti = []
        celebrationBurstScale = 0
        celebrationBurstOpacity = 0
        shopVM.refresh()
    }
    
    // MARK: - 扭蛋庆祝特效
    
    private func startCelebrationEffects() {
        let colors: [Color] = [
            Color(hex: "FFD700"), Color(hex: "f5a623"),
            .white, Color(hex: "f7d63b"),
            Color.orange.opacity(0.8), Color.pink.opacity(0.6)
        ]
        let centerX = UIScreen.main.bounds.width / 2
        let centerY = UIScreen.main.bounds.height / 2.2
        
        var newParticles: [(id: Int, pos: CGPoint, opacity: Double, color: Color, size: CGFloat)] = []
        for i in 0..<50 {
            let angle = Double(i) * 7.2 * .pi / 180
            newParticles.append((
                id: i,
                pos: CGPoint(x: centerX, y: centerY),
                opacity: 1,
                color: colors.randomElement()!,
                size: CGFloat.random(in: 5...16)
            ))
            DispatchQueue.main.asyncAfter(deadline: .now() + Double.random(in: 0...0.4)) {
                let dist = CGFloat.random(in: 100...320)
                if i < celebrationParticles.count {
                    withAnimation(.easeOut(duration: 0.9)) {
                        celebrationParticles[i].pos = CGPoint(x: centerX + cos(angle) * dist, y: centerY + sin(angle) * dist - 30)
                        celebrationParticles[i].opacity = 0
                    }
                }
            }
        }
        celebrationParticles = newParticles
        
        let screenW = UIScreen.main.bounds.width
        let confettiColors: [Color] = [
            Color(hex: "FFD700"), Color(hex: "f5a623"),
            Color(hex: "d5ec26"), .white,
            Color.pink.opacity(0.7), Color.orange.opacity(0.7),
            Color(hex: "f7d63b")
        ]
        var newConfetti: [(id: Int, x: CGFloat, y: CGFloat, rotation: Double, color: Color, size: CGSize, delay: Double)] = []
        for i in 0..<40 {
            let delay = Double.random(in: 0...1.0)
            newConfetti.append((
                id: i,
                x: CGFloat.random(in: 0...screenW),
                y: CGFloat.random(in: -200...(-20)),
                rotation: Double.random(in: 0...360),
                color: confettiColors.randomElement()!,
                size: CGSize(width: CGFloat.random(in: 6...12), height: CGFloat.random(in: 12...24)),
                delay: delay
            ))
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                if i < celebrationConfetti.count {
                    withAnimation(.easeIn(duration: 2.5)) {
                        celebrationConfetti[i].y = UIScreen.main.bounds.height + 200
                        celebrationConfetti[i].rotation += Double.random(in: 180...720)
                    }
                }
            }
        }
        celebrationConfetti = newConfetti
        
        withAnimation(.spring(response: 0.4, dampingFraction: 0.5)) {
            celebrationBurstScale = 1
            celebrationBurstOpacity = 1
        }
    }
    
    // MARK: - Purchase Confirmation Overlay
    
    private func purchaseOverlay(item: ShopItem) -> some View {
        ZStack {
            // 半透明背景
            Color.black.opacity(0.4)
                .ignoresSafeArea()
                .onTapGesture {
                    selectedItem = nil
                }
            
            // 弹窗卡片
            VStack(spacing: 17) {
                VStack(spacing: 6) {
                    // 图标
                    ZStack {
                        if !item.imageName.isEmpty {
                            Image(item.imageName)
                                .resizable()
                                .aspectRatio(contentMode: .fit)
                        } else {
                            Text(itemIcon(for: item))
                                .font(.system(size: 68))
                        }
                        
                        // 稀有度星级
                        if item.category == .outfit {
                            Image("star_rarity_\(item.rarity.starCount)")
                                .resizable()
                                .aspectRatio(contentMode: .fit)
                                .offset(y: -8)
                        }
                    }
                    .frame(width: 112, height: 112)
                    .padding(.top, 2)
                    
                    VStack(spacing: 4) {
                        // 名称
                        Text(item.name)
                            .dymonFont(size: 24, weight: .bold)
                            .foregroundColor(Color(hex: "1a1a1a"))
                        
                        // 简介
                        Text(item.description)
                            .dymonFont(size: 16, weight: .medium)
                            .foregroundColor(.gray)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 6) {
                        Image(systemName: "sparkles")
                            .font(.system(size: 14, weight: .semibold))
                        Text("使用方式")
                            .dymonFont(size: 14, weight: .bold)
                    }
                    .foregroundColor(Color(hex: "f5a623"))
                    
                    Text(usageDescription(for: item))
                        .dymonFont(size: 14)
                        .foregroundColor(Color(hex: "555555"))
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
                .background(Color(hex: "fff7ea"))
                .cornerRadius(12)
                
                // 价格
                HStack(spacing: 6) {
                    Image("emoji_coin")
                        .resizable()
                        .frame(width: 26, height: 26)
                    Text("\(item.price)")
                        .dymonFont(size: 21, weight: .bold)
                }
                .foregroundColor(.brown)
                .padding(.vertical, 8)
                
                // 按钮
                VStack(spacing: 8) {
                    Button {
                        let success = shopVM.purchase(item)
                        selectedItem = nil
                        if success {
                            purchaseResultMessage = "购买成功！"
                        } else {
                            purchaseResultMessage = "便便金币不够！"
                        }
                        showPurchaseAlert = true
                    } label: {
                        Text("立即购买")
                            .dymonFont(size: 18, weight: .bold)
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 13)
                            .background(Color.orange)
                            .cornerRadius(12)
                    }
                    
                    Button {
                        selectedItem = nil
                    } label: {
                        Text("不，谢谢")
                            .dymonFont(size: 16)
                            .foregroundColor(.gray)
                            .padding(.vertical, 2)
                    }
                }
                .padding(.top, 6)
            }
            .padding(22)
            .background(Color.white)
            .cornerRadius(22)
            .shadow(color: .black.opacity(0.15), radius: 20, x: 0, y: 8)
            .padding(.horizontal, 34)
        }
        .transition(.opacity)
        .animation(.easeInOut(duration: 0.2), value: selectedItem != nil)
    }
    
    private func itemIcon(for item: ShopItem) -> String {
        switch item.type {
        case .headwear: return "🎩"
        case .eyewear: return "👓"
        case .necklace: return "📿"
        case .earring: return "💎"
        case .excuseNote: return "📝"
        case .treatPack: return "🎁"
        }
    }
    
    private func usageDescription(for item: ShopItem) -> String {
        switch item.category {
        case .outfit:
            if item.backgroundImageName != nil {
                return "可在商店或个人信息页装备，主页同步装扮与背景。"
            }
            return "可在商店或个人信息页装备，主页狗狗会显示它。"
        case .prop:
            switch item.type {
            case .excuseNote:
                return "自动存入，最多 30 张；漏签后签到时自动抵扣。"
            case .treatPack:
                return "立即获得 5 个零食，回主页喂食使用。"
            default:
                return "购买后自动生效。"
            }
        }
    }
}

// MARK: - Shop Item Card

struct ShopItemCard: View {
    let item: ShopItem
    let action: () -> Void
    
    var body: some View {
        VStack(spacing: 10) {
            // 图标区域
            ZStack {
                if !item.imageName.isEmpty {
                    Image(item.imageName)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                } else {
                    Text(itemTypeIcon)
                        .font(.system(size: 40))
                }
                
                // 稀有度星级（满铺覆盖）
                if item.category == .outfit {
                    Image("star_rarity_\(item.rarity.starCount)")
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .offset(y: -8)
                }
            }
            .frame(height: 120)
            
            // 名称
            Text(item.name)
                .dymonFont(size: 18, weight: .bold)
                .foregroundColor(Color(hex: "1a1a1a"))
                .lineLimit(1)
                .minimumScaleFactor(0.82)
            
            // 描述
            Text(item.description)
                .dymonFont(size: 13)
                .foregroundColor(.gray)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .frame(minHeight: 34, alignment: .top)
            
            // 价格/状态
            if item.isPurchased && item.category == .outfit {
                Text(item.isEquipped ? "已装备" : "点击装备")
                    .dymonFont(size: 15, weight: .bold)
                    .foregroundColor(item.isEquipped ? .green : .blue)
            } else {
                HStack(spacing: 3) {
                    Image("emoji_coin")
                        .resizable()
                        .frame(width: 16, height: 16)
                    Text("\(item.price)")
                        .dymonFont(size: 15, weight: .bold)
                }
                .foregroundColor(.brown)
            }
        }
        .padding()
        .frame(maxWidth: .infinity)
        .background(Color.white)
        .cornerRadius(16)
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(item.category == .outfit ? Color(hex: item.rarity.color).opacity(item.rarity == .common ? 0 : 0.5) : Color.clear, lineWidth: item.rarity == .legendary ? 2 : 1)
        )
        .shadow(color: .black.opacity(0.1), radius: 5, x: 0, y: 2)
        .onTapGesture {
            action()
        }
    }
    
    private var itemTypeIcon: String {
        switch item.type {
        case .headwear: return "🎩"
        case .eyewear: return "👓"
        case .necklace: return "📿"
        case .earring: return "💎"
        case .excuseNote: return "📝"
        case .treatPack: return "🎁"
        }
    }
}

struct ShopView_Previews: PreviewProvider {
    static var previews: some View {
        ShopView()
            .environmentObject(ShopViewModel())
    }
}
