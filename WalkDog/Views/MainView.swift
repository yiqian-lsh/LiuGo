import SwiftUI

// 自定义形状：顶部圆角，底部直角
struct BottomBarShape: Shape {
    let cornerRadius: CGFloat
    
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let r = cornerRadius
        
        path.move(to: CGPoint(x: r, y: 0))
        path.addLine(to: CGPoint(x: rect.width - r, y: 0))
        path.addQuadCurve(to: CGPoint(x: rect.width, y: r), control: CGPoint(x: rect.width, y: 0))
        path.addLine(to: CGPoint(x: rect.width, y: rect.height))
        path.addLine(to: CGPoint(x: 0, y: rect.height))
        path.addLine(to: CGPoint(x: 0, y: r))
        path.addQuadCurve(to: CGPoint(x: r, y: 0), control: CGPoint(x: 0, y: 0))
        path.closeSubpath()
        
        return path
    }
}

struct MainView: View {
    @EnvironmentObject var dogVM: DogViewModel
    @EnvironmentObject var walkVM: WalkViewModel
    @EnvironmentObject var shopVM: ShopViewModel
    
    @State private var showShop = false
    @State private var showTreatRecord = false
    @State private var showProfile = false
    @State private var showSettings = false
    @State private var showSignIn = false
    @State private var showWalking = false
    @State private var showHomePopup = false
    @State private var showPoopCoinOnDog = false
    @State private var isAnimatingFeed = false
    @State private var showFeedAlert = false
    @State private var feedAlertMessage = ""
    @State private var showEatAnimation = false
    @State private var eatAnimationRestartToken = 0
    @State private var pendingEatAnimationCount = 0
    @State private var showDefaultExpression = true
    @State private var outfitUpdateTrigger = false
    @State private var showFeedingProgress = false
    @State private var showFeedingSparkles = false
    @State private var feedingSparkleID = 0
    @State private var feedingFeedbackTask: Task<Void, Never>?
    
    // 主页随机文案相关
    @State private var currentHomeText: String = ""
    @State private var displayedHomeText: String = ""
    @State private var homeTypewriterTask: Task<Void, Never>?
    @State private var homeTextChangeTask: Task<Void, Never>?
    @State private var homeCharIndex: Int = 0
    
    // 主页文案数组
    private let homeTexts = [
        "小狗发呆中，勿扰",
        "正在思考：待会儿吃什么",
        "铲屎的，快来陪我",
        "只想贴贴，不想走路",
        "全世界最乖的狗狗在此",
        "再不理我，我就撒娇啦",
        "为了吃，我可以很乖",
        "零食到位，一切都好说",
        "闻到零食的味道了",
        "快乐小狗，无忧无虑",
        "只要有吃的，我就是乖小狗",
        "今日运动量：摇尾巴",
        "什么时候开饭",
        "躺平是小狗的基本素养",
        "我超乖，快夸我",
        "只想贴贴，不想干活",
        "你看，我在和地板贴贴",
        "到底什么时候陪我玩啊",
        "你的手机，好像比我好玩",
        "我没事，只是有点想出门",
        "尾巴摇一摇，烦恼全忘掉",
        "今天的云，看起来软软的",
        "闻到一点香味，是什么好吃的",
        "发呆也是正经事",
        "什么都不用想，就很舒服",
        "我刚刚要干嘛来着？忘了",
        "嘿嘿，我是只可爱小狗",
        "好像有人在看我，装乖一点",
        "嘿嘿，偷偷笑一下",
        "累了，让我躺一会儿",
        "我在想，我在想什么呢",
        "等会儿会不会有好吃的",
        "偷偷尝一口，应该没人发现",
        "这个拖鞋好像挺好吃的",
        "再等一会儿，就能出门了",
        "垃圾桶里到底有什么呀",
        "在哪里跌倒，就在哪里躺好",
        "玩具扔这么远，我不捡了",
        "完蛋，我被小狗包围了",
        "你在吃啥，让我尝尝"
    ]
    
    private let feedingFeedbackTexts = [
        "好吃！还想要一口",
        "尾巴摇起来了",
        "今天也被照顾到了",
        "零食到位，心情很好",
        "再来一口也不是不行",
        "这口我宣布很好吃",
        "小狗能量补充中",
        "快乐值加一点点",
        "已经开始期待下一口",
        "谢谢你记得喂我",
        "今天的零食也很香",
        "嘴角悄悄上扬",
        "这是什么神仙零食",
        "被零食哄好了",
        "心情变得软乎乎"
    ]
    
    private let storage = StorageService.shared
    private let bottomBarRatio: CGFloat = 0.17
    
    // 当前已装备的装扮（ShopItem），用于显示叠加图层
    private var equippedOutfitImages: [String] {
        ShopItem.outfits
            .filter { storage.isItemEquipped($0.id) }
            .map { $0.outfitImageName }
            .filter { !$0.isEmpty }
    }
    
    // 当前已装备装扮对应的主页背景图
    private var equippedBackgroundImage: String? {
        ShopItem.outfits
            .filter { storage.isItemEquipped($0.id) }
            .compactMap { $0.backgroundImageName }
            .first
    }
    private let bottomBarCornerRadius: CGFloat = 60
    private let maxFeedPerWalk = 5
    
    private var dogNameTitleStyle: DogNameTitleStyle {
        DogNameTitleStyle(name: dogVM.dog.name)
    }
    
    private func syncPoopCoinVisibility() {
        showPoopCoinOnDog = storage.user.hasPendingPoopCoin
    }
    
    private func handlePendingEndWalkFromNotification(force: Bool = false) {
        let hasPendingRequest = UserDefaults.standard.bool(forKey: "pending_end_walk_from_notification")
        guard force || hasPendingRequest else { return }
        UserDefaults.standard.set(false, forKey: "pending_end_walk_from_notification")
        guard walkVM.isWalking else { return }
        walkVM.endWalk()
        showWalking = false
    }
    
    var body: some View {
        GeometryReader { geometry in
            let bottomBarHeight = geometry.size.height * bottomBarRatio
            let buttonDiameter = geometry.size.width / 3
            let buttonCenterY = geometry.size.height - bottomBarHeight
            let bottomButtonSize = bottomBarHeight * 0.29
            
            ZStack(alignment: .bottom) {
                // 背景
                if let bgName = equippedBackgroundImage {
                    Image(bgName)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(width: geometry.size.width, height: geometry.size.height)
                        .clipped()
                        .ignoresSafeArea()
                } else {
                    LinearGradient(
                        colors: [Color(hex: "002a8b"), Color(hex: "002a8b")],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .ignoresSafeArea()
                }
                
                VStack(spacing: 0) {
                    topButtonRow
                        .padding(.top, 16)
                        .padding(.horizontal, 24)
                    
                    // 狗狗名字和文案
                    VStack(spacing: 8) {
                        // 狗狗名字
                        Text(dogVM.dog.name)
                            .dymonFont(size: dogNameTitleStyle.fontSize, weight: .bold)
                            .foregroundColor(.white)
                            .lineLimit(1)
                            .minimumScaleFactor(dogNameTitleStyle.minimumScale)
                            .scaleEffect(x: dogNameTitleStyle.horizontalScale, y: 1, anchor: .center)
                            .frame(maxWidth: .infinity)
                        
                        // 文案区：寄养时替换、否则显示随机文案
                        if dogVM.dog.isFostering {
                            Text("正在寄养中")
                                .dymonFont(size: 24)
                                .foregroundColor(.white.opacity(0.7))
                                .padding(.top, dogNameTitleStyle.statusTopPadding)
                        } else {
                            Text(displayedHomeText)
                                .dymonFont(size: 28)
                                .foregroundColor(.white.opacity(0.8))
                                .padding(.top, dogNameTitleStyle.subtitleTopPadding)
                            
                            if showFeedingProgress {
                                feedingProgressDots
                                    .padding(.top, 4)
                                    .transition(.opacity.combined(with: .scale(scale: 0.96)))
                            }
                        }
                    }
                    .offset(y: 30)
                    
                    Spacer()
                }
                
                // 寄养状态：用寄养动画替换狗图/表情/装扮全部层
                if dogVM.dog.isFostering {
                    AnimatedGIFView(gifName: "FosteringAnimation", isPlaying: .constant(true), loop: true)
                        .frame(width: 545, height: 545)
                        .position(x: geometry.size.width / 2, y: geometry.size.height - 545 / 2)
                        .zIndex(0)
                        .allowsHitTesting(false)
                } else {
                    // 狗狗图片 - 545x545，底部贴着手机底部，水平居中，位于底框下层
                    DogView()
                        .frame(width: 545, height: 545)
                        .position(x: geometry.size.width / 2, y: geometry.size.height - 545 / 2)
                        .zIndex(0)
                    
                    // 表情动画 - 和狗狗图片同位置同尺寸，在上一层，循环播放
                    AnimatedGIFView(gifName: "DogExpressionAnimation", isPlaying: .constant(true), loop: true)
                        .frame(width: 545, height: 545)
                        .position(x: geometry.size.width / 2, y: geometry.size.height - 545 / 2)
                        .zIndex(1)
                        .allowsHitTesting(false)
                        .opacity(showDefaultExpression ? 1 : 0)
                    
                    // 吃零食动画 - 位置尺寸和表情图片一致
                    AnimatedGIFView(
                        gifName: "EatAnimation",
                        isPlaying: $showEatAnimation,
                        restartToken: eatAnimationRestartToken,
                        onPlaybackFinished: handleEatAnimationFinished
                    )
                        .frame(width: 545, height: 545)
                        .position(x: geometry.size.width / 2, y: geometry.size.height - 545 / 2)
                        .zIndex(2)
                        .allowsHitTesting(false)
                        .opacity(showEatAnimation ? 1 : 0)
                        .onChange(of: showEatAnimation) { _, newValue in
                            if !newValue && pendingEatAnimationCount == 0 {
                                showDefaultExpression = true
                            }
                        }
                    
                    // 已装备的装扮叠加层 - 在表情动画上层，便便金币下层
                    // 尺寸位置与表情动画一致：545x545，底部上移避免遮挡底部按钮
                    // 使用 id(outfitUpdateTrigger) 在商店关闭时强制刷新
                    ForEach(equippedOutfitImages, id: \.self) { imgName in
                        Image(imgName)
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .frame(width: 545, height: 545)
                            .position(x: geometry.size.width / 2, y: geometry.size.height - 545 / 2)
                            .zIndex(3)
                            .allowsHitTesting(false)
                    }
                    .id(outfitUpdateTrigger)
                    
                    if showFeedingSparkles {
                        FeedingSparkleBurst()
                            .id(feedingSparkleID)
                            .frame(width: 310, height: 230)
                            .position(x: geometry.size.width / 2 + 8, y: geometry.size.height - 355)
                            .zIndex(4)
                            .allowsHitTesting(false)
                            .transition(.opacity)
                    }
                }
                
                // 便便金币按钮 - 位于屏幕中央
                if showPoopCoinOnDog {
                    poopCoinButton
                        .position(x: geometry.size.width / 2, y: geometry.size.height / 2)
                        .zIndex(10)  // 确保在最上层
                }
                
                // 底部栏
                bottomBar(h: bottomBarHeight, buttonSize: bottomButtonSize)
                    .zIndex(5)
                
                // Go 按钮 - 水平居中，中心对齐底部栏顶部
                Button(action: {
                    guard !dogVM.dog.isFostering else { return }
                    HapticManager.shared.medium()
                    walkVM.startWalk()
                    showPoopCoinOnDog = false
                    showWalking = true
                }) {
                    Image("MainGoButton")
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: buttonDiameter, height: buttonDiameter)
                }
                .disabled(dogVM.dog.isFostering)
                .position(
                    x: geometry.size.width / 2,
                    y: buttonCenterY
                )
                .zIndex(6)
                
                // 主页按钮弹出层 - 位于底部栏上方，主页按钮正上方
                if showHomePopup {
                    VStack(spacing: 8) {
                        homePopupContent(buttonSize: bottomButtonSize)
                    }
                    .position(
                        x: 55,
                        y: buttonCenterY - bottomButtonSize - 50
                    )
                }
            }
            .onTapGesture {
                if showHomePopup {
                    showHomePopup = false
                }
            }
        }
        .ignoresSafeArea(.container, edges: .bottom)
        .fullScreenCover(isPresented: $showWalking) {
            WalkingView()
                .environmentObject(walkVM)
                .environmentObject(dogVM)
        }
        .fullScreenCover(isPresented: $showShop) {
            ShopView()
                .onDisappear {
                    // 返回主页时刷新装扮叠加层
                    outfitUpdateTrigger.toggle()
                    shopVM.refresh()
                }
        }
        .sheet(isPresented: $showTreatRecord) {
            TreatRecordView()
        }
        .sheet(isPresented: $showProfile) {
            ProfileView()
                .environmentObject(dogVM)
                .environmentObject(shopVM)
                .onDisappear {
                    outfitUpdateTrigger.toggle()
                    shopVM.refresh()
                }
        }
        .sheet(isPresented: $showSettings) {
            SettingsView()
        }
        .sheet(isPresented: $showSignIn) {
            SignInView()
                .environmentObject(shopVM)
        }
        .alert("提示", isPresented: $showFeedAlert) {
            Button("确定", role: .cancel) {}
        } message: {
            Text(feedAlertMessage)
        }
        .onAppear {
            dogVM.refresh()
            shopVM.refresh()
            syncPoopCoinVisibility()
            // 初始化随机文案
            currentHomeText = homeTexts.randomElement() ?? homeTexts[0]
            startHomeTypewriterTimer()
            handlePendingEndWalkFromNotification()
        }
        .onChange(of: showWalking) { _, newValue in
            if !newValue {
                syncPoopCoinVisibility()
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .endWalkFromNotification)) { _ in
            handlePendingEndWalkFromNotification(force: true)
        }
        .onDisappear {
            stopHomeTypewriterTimer()
            feedingFeedbackTask?.cancel()
        }
    }
    
    private var feedingProgressDots: some View {
        HStack(spacing: 6) {
            ForEach(0..<maxFeedPerWalk, id: \.self) { index in
                Circle()
                    .fill(index < storage.user.dailyFeedCount ? Color.white.opacity(0.9) : Color.white.opacity(0.22))
                    .frame(width: 6, height: 6)
                    .scaleEffect(index == max(storage.user.dailyFeedCount - 1, 0) ? 1.18 : 1)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(Color.black.opacity(0.12))
        .clipShape(Capsule())
        .animation(.spring(response: 0.24, dampingFraction: 0.7), value: storage.user.dailyFeedCount)
    }
    
    // MARK: - Dog Image View with Animation
    
    private var dogImageView: some View {
        ZStack {
            DogView()
                .scaleEffect(isAnimatingFeed ? 1.15 : 1.0)
                .animation(.spring(response: 0.3, dampingFraction: 0.5), value: isAnimatingFeed)
            
            if showPoopCoinOnDog {
                poopCoinButton
            }
        }
    }
    
    // MARK: - Poop Coin Button
    
    private var poopCoinButton: some View {
        Button(action: {
            AudioManager.shared.play("collect-points")
            storage.addCoins(
                1,
                source: .feeding,
                title: "喂食奖励",
                detail: "喂饱后收集便便金币",
                contextID: "feeding-poop-coin:\(Calendar.current.startOfDay(for: Date()).timeIntervalSince1970)"
            )
            storage.user.hasPendingPoopCoin = false
            storage.saveData()
            HapticManager.shared.success()
            showPoopCoinOnDog = false
            shopVM.refresh()
        }) {
            Image("PoopCoin")
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(width: 200, height: 200)
                .shadow(color: .white.opacity(0.9), radius: 25, x: 0, y: 0)
        }
        .modifier(FloatModifier())
        .transition(.scale)
    }

// MARK: - Float Up/Down Animation Modifier
struct FloatModifier: ViewModifier {
    @State private var offset: CGFloat = 0
    
    func body(content: Content) -> some View {
        content
            .offset(y: offset)
            .animation(.easeInOut(duration: 1.0).repeatForever(autoreverses: true), value: offset)
            .onAppear {
                offset = -15
            }
    }
}
    
    // MARK: - Home Popup Content
    
    private func homePopupContent(buttonSize: CGFloat) -> some View {
        VStack(spacing: 12) {
            // 喂食按钮
            Button(action: {
                handleFeeding()
                HapticManager.shared.light()
            }) {
                Image("FeedingButton")
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 61, height: 61)
            }
            .disabled(dogVM.dog.isFostering || walkVM.isWalking) // 寄养中或遛狗中不能点击
            .offset(y: 40)  // 向下移动
        }
    }
    
    // MARK: - Feeding Logic
    
    private func handleFeeding() {
        guard !dogVM.dog.isFostering else { return }
        
        if storage.user.hasFedToday || storage.user.dailyFeedCount >= maxFeedPerWalk {
            feedAlertMessage = "吃饱了，等遛完后再吃吧"
            showFeedAlert = true
            return
        }
        
        guard storage.user.treats >= 1 else { return }
        
        // 消耗1个零食并记录今日喂食进度
        storage.user.treats -= 1
        storage.user.dailyFeedCount += 1
        storage.saveData()
        shopVM.refresh()
        
        // 喂食每日任务检测
        let dc = storage.user.dailyFeedCount
        if dc == 2 { storage.completeDailyTask(type: .feed2Times) }
        if dc == 3 { storage.completeDailyTask(type: .feed3Times) }
        if dc == 5 { storage.completeDailyTask(type: .feed5Times) }
        if dc >= 2 || dc == 3 || dc == 5 { shopVM.refresh() }
        
        let isNowFull = storage.user.dailyFeedCount >= maxFeedPerWalk
        triggerFeedAnimation()
        triggerFeedingFeedback(isFull: isNowFull)
        enqueueEatAnimation()
        
        // 检查是否弹出便便金币
        if isNowFull {
            storage.user.hasFedToday = true
            storage.user.hasPendingPoopCoin = true
            storage.saveData()
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                guard storage.user.hasPendingPoopCoin else { return }
                withAnimation(.spring(response: 0.4, dampingFraction: 0.68)) {
                    showPoopCoinOnDog = true
                }
            }
        }
    }
    
    private func triggerFeedAnimation() {
        isAnimatingFeed = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            isAnimatingFeed = false
        }
    }
    
    private func triggerFeedingFeedback(isFull: Bool) {
        feedingFeedbackTask?.cancel()
        homeTypewriterTask?.cancel()
        
        let feedbackText = isFull ? "吃饱啦，送你一枚便便金币" : feedingFeedbackTexts.randomElement() ?? "好吃！还想要一口"
        currentHomeText = feedbackText
        withAnimation(.easeOut(duration: 0.18)) {
            showFeedingProgress = true
            showFeedingSparkles = true
            feedingSparkleID += 1
        }
        let currentSparkleID = feedingSparkleID
        startHomeTypewriterAnimation()
        
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.35) {
            if currentSparkleID == feedingSparkleID {
                withAnimation(.easeOut(duration: 0.25)) {
                    showFeedingSparkles = false
                }
            }
        }
        
        feedingFeedbackTask = Task {
            let holdTime: UInt64 = isFull ? 4_600_000_000 : 4_000_000_000
            try? await Task.sleep(nanoseconds: holdTime)
            guard !Task.isCancelled else { return }
            await MainActor.run {
                withAnimation(.easeOut(duration: 0.2)) {
                    showFeedingProgress = false
                }
                pickNewRandomHomeText()
            }
        }
    }
    
    private func enqueueEatAnimation() {
        pendingEatAnimationCount += 1
        playNextEatAnimationIfNeeded()
    }
    
    private func playNextEatAnimationIfNeeded() {
        guard !showEatAnimation, pendingEatAnimationCount > 0 else { return }
        pendingEatAnimationCount -= 1
        showDefaultExpression = false
        eatAnimationRestartToken += 1
        showEatAnimation = true
        AudioManager.shared.play("eating")
    }
    
    private func handleEatAnimationFinished() {
        if pendingEatAnimationCount > 0 {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                playNextEatAnimationIfNeeded()
            }
        } else {
            showDefaultExpression = true
        }
    }
    
    // MARK: - Top Button Row
    
    private var topButtonRow: some View {
        HStack(spacing: 16) {
            Button(action: {
                HapticManager.shared.light()
                showTreatRecord = true
            }) {
                HStack(spacing: 8) {
                    Image("MainFoodButton")
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 44, height: 44)
                    Text("\(storage.user.treats)")
                        .dymonFont(size: 16, weight: .bold)
                        .foregroundColor(.white)
                }
            }

            Spacer()

            Button(action: {
                HapticManager.shared.light()
                showShop = true
            }) {
                HStack(spacing: 8) {
                    Image("MainDogShitButton")
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 44, height: 44)
                    Text("\(storage.user.coins)")
                        .dymonFont(size: 16, weight: .bold)
                        .foregroundColor(.white)
                }
            }

            Spacer()

            Button(action: {
                HapticManager.shared.light()
                showSignIn = true
            }) {
                HStack(spacing: 8) {
                    Image("MainDateButton")
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 44, height: 44)
                    Text("\(storage.user.streakDays)天")
                        .dymonFont(size: 16, weight: .bold)
                        .foregroundColor(.white)
                }
            }
        }
    }
    
    // MARK: - Bottom Bar
    
    private func bottomBar(h: CGFloat, buttonSize: CGFloat) -> some View {
        HStack {
            Button(action: {
                HapticManager.shared.light()
                showHomePopup.toggle()
            }) {
                Image("MainHomeButton")
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: buttonSize, height: buttonSize)
            }

            Spacer()

            Button(action: {
                HapticManager.shared.light()
                showProfile = true
            }) {
                Image("MainSettingButton")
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
                .fill(Color(hex: "0b40bb"))
        )
    }
    
    // MARK: - 主页打字机文案
    
    private func startHomeTypewriterTimer() {
        // 每60秒更换文案
        homeTextChangeTask = Task {
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 60_000_000_000)
                await MainActor.run { pickNewRandomHomeText() }
            }
        }
        
        // 开始打字动画
        startHomeTypewriterAnimation()
    }
    
    private func stopHomeTypewriterTimer() {
        homeTypewriterTask?.cancel()
        homeTypewriterTask = nil
        homeTextChangeTask?.cancel()
        homeTextChangeTask = nil
    }
    
    private func pickNewRandomHomeText() {
        // 停止当前打字动画
        homeTypewriterTask?.cancel()
        homeCharIndex = 0
        displayedHomeText = ""
        
        // 随机选一条文案（避免和当前相同）
        var newText = homeTexts.randomElement() ?? homeTexts[0]
        while newText == currentHomeText && homeTexts.count > 1 {
            newText = homeTexts.randomElement() ?? homeTexts[0]
        }
        currentHomeText = newText
        
        // 开始打字动画
        startHomeTypewriterAnimation()
    }
    
    private func startHomeTypewriterAnimation() {
        homeCharIndex = 0
        displayedHomeText = ""
        
        homeTypewriterTask = Task { [self] in
            let text = self.currentHomeText
            while self.homeCharIndex < text.count && !Task.isCancelled {
                let index = text.index(text.startIndex, offsetBy: self.homeCharIndex)
                await MainActor.run {
                    self.displayedHomeText.append(text[index])
                    self.homeCharIndex += 1
                }
                try? await Task.sleep(nanoseconds: 100_000_000) // 0.1秒
            }
        }
    }
}

private struct DogNameTitleStyle {
    let fontSize: CGFloat
    let horizontalScale: CGFloat
    let minimumScale: CGFloat
    let subtitleTopPadding: CGFloat
    let statusTopPadding: CGFloat
    
    init(name: String) {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let characterCount = trimmedName.count
        let usesCJK = trimmedName.containsCJKCharacter
        
        if usesCJK && characterCount <= 2 {
            fontSize = 86
            horizontalScale = 0.92
            minimumScale = 0.62
            subtitleTopPadding = 4
            statusTopPadding = 19
        } else if usesCJK && characterCount <= 4 {
            fontSize = 78
            horizontalScale = 0.95
            minimumScale = 0.56
            subtitleTopPadding = 12
            statusTopPadding = 27
        } else {
            fontSize = 70
            horizontalScale = 1
            minimumScale = 0.5
            subtitleTopPadding = 20
            statusTopPadding = 35
        }
    }
}

private extension String {
    var containsCJKCharacter: Bool {
        unicodeScalars.contains { scalar in
            (0x4E00...0x9FFF).contains(Int(scalar.value)) ||
            (0x3400...0x4DBF).contains(Int(scalar.value)) ||
            (0xF900...0xFAFF).contains(Int(scalar.value))
        }
    }
}

struct MainView_Previews: PreviewProvider {
    static var previews: some View {
        MainView()
            .environmentObject(DogViewModel())
            .environmentObject(WalkViewModel())
            .environmentObject(ShopViewModel())
    }
}

private struct FeedingSparkleBurst: View {
    @State private var animate = false
    
    private let particles: [(x: CGFloat, y: CGFloat, color: Color, size: CGFloat, rotation: Double)] = [
        (-128, 34, Color(hex: "FF7CAB").opacity(0.98), 24, -12),
        (-82, -28, Color(hex: "FFD66B").opacity(0.97), 28, 10),
        (-26, 20, Color(hex: "FF8EC3").opacity(0.96), 22, -8),
        (36, -42, Color(hex: "FFB1D2").opacity(0.98), 24, 14),
        (92, 28, Color(hex: "FFD66B").opacity(0.95), 21, -14),
        (132, -8, Color(hex: "FF7CAB").opacity(0.94), 20, 9),
        (58, 70, Color(hex: "FFB1D2").opacity(0.96), 18, -6)
    ]
    
    var body: some View {
        ZStack {
            ForEach(Array(particles.enumerated()), id: \.offset) { index, particle in
                stickerHeart(color: particle.color, size: particle.size)
                    .rotationEffect(.degrees(animate ? particle.rotation : particle.rotation * 0.35))
                    .scaleEffect(animate ? 1.4 : 0.58)
                    .opacity(animate ? 0.08 : 1)
                    .offset(
                        x: particle.x,
                        y: particle.y + (animate ? -90 - CGFloat(index * 7) : 0)
                    )
                    .animation(
                        .easeOut(duration: 1.35).delay(Double(index) * 0.045),
                        value: animate
                    )
            }
        }
        .onAppear {
            animate = true
        }
    }
    
    private func stickerHeart(color: Color, size: CGFloat) -> some View {
        ZStack {
            Image(systemName: "heart.fill")
                .font(.system(size: size + 6, weight: .black))
                .foregroundColor(.white)
                .shadow(color: .black.opacity(0.08), radius: 2, y: 1)
            
            Image(systemName: "heart.fill")
                .font(.system(size: size, weight: .black))
                .foregroundColor(color)
        }
    }
}
