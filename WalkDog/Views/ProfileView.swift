import SwiftUI

// MARK: - 个人信息页面
struct ProfileView: View {
    @Environment(\.dismiss) var dismiss
    @EnvironmentObject var dogVM: DogViewModel
    @EnvironmentObject var shopVM: ShopViewModel
    
    @State private var showSettings = false
    
    private let storage = StorageService.shared
    
    // 今日遛狗次数
    private var todayWalkCount: Int {
        storage.walkSessions.filter {
            guard let endTime = $0.endTime else { return false }
            return Calendar.current.isDateInToday(endTime) && $0.isTaskCompleted
        }.count
    }
    
    // 当前装备的装扮对应的商店图标名
    private var equippedIcon: String? {
        ShopItem.outfits
            .first { storage.isItemEquipped($0.id) }
            .flatMap { $0.imageName.isEmpty ? nil : $0.imageName }
    }
    
    // 已购买的装扮列表
    private var purchasedOutfits: [ShopItem] {
        shopVM.outfits.filter { $0.isPurchased }
    }
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 24) {
                    // 狗狗图片
                    dogCard
                    
                    // 狗狗信息 - 左中右三列
                    dogInfoSection
                    
                    // 每日随机任务
                    dailyTasksSection
                    
                    // 已购买的装扮（使用商店图标，2列）
                    purchasedOutfitsSection
                    
                    // 今日/连续签到统计
                    statsSection
                }
                .padding(.top, 16)
                .padding(.bottom, 32)
            }
            .background(Color(hex: "0b40bb").ignoresSafeArea())
            .navigationTitle("个人信息")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button(action: { dismiss() }) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 18, weight: .bold))
                            .foregroundColor(.white.opacity(0.55))
                    }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(action: { showSettings = true }) {
                        Image(systemName: "gearshape")
                            .font(.system(size: 18, weight: .medium))
                            .foregroundColor(.white.opacity(0.55))
                    }
                }
            }
            .toolbarBackground(Color(hex: "0b40bb"), for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .sheet(isPresented: $showSettings) {
                SettingsView()
            }
            .onAppear {
                dogVM.refresh()
                shopVM.refresh()
                storage.refreshDailyTasks()
            }
        }
    }
    
    // MARK: - 狗狗装扮图标卡片
    private var dogCard: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 20)
                .fill(Color.white.opacity(0.15))
                .shadow(color: .black.opacity(0.15), radius: 8, y: 4)
            
            if let icon = equippedIcon {
                Image(icon)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .padding(10)
            } else {
                Image("ProfileDogDefault")
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .padding(10)
            }
        }
        .frame(height: 200)
        .padding(.horizontal, 20)
    }
    
    // MARK: - 狗狗信息（左中右排列）
    private var dogInfoSection: some View {
        HStack(spacing: 0) {
            infoItem(label: "名字", value: dogVM.dog.name)
            Divider()
                .frame(width: 1, height: 44)
                .background(Color.white.opacity(0.3))
            infoItem(label: "段位", value: dogVM.dog.rank.rawValue)
            Divider()
                .frame(width: 1, height: 44)
                .background(Color.white.opacity(0.3))
            infoItem(label: "强度", value: dogVM.dog.intensity.rawValue)
        }
        .padding(20)
        .background(
            RoundedRectangle(cornerRadius: 20)
                .fill(Color.white.opacity(0.15))
        )
        .padding(.horizontal, 20)
    }
    
    private func infoItem(label: String, value: String) -> some View {
        VStack(spacing: 4) {
            Text(value)
                .dymonFont(size: 20, weight: .bold)
                .foregroundColor(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(label)
                .dymonFont(size: 12)
                .foregroundColor(.white.opacity(0.6))
        }
        .frame(maxWidth: .infinity)
    }
    
    // MARK: - 今日/连续签到统计
    private var statsSection: some View {
        HStack(spacing: 0) {
            statsItem(value: "\(todayWalkCount)", label: "今日完成")
            Divider()
                .frame(width: 1, height: 40)
                .background(Color.white.opacity(0.3))
            statsItem(value: "\(storage.user.streakDays)", label: "连续签到")
            Divider()
                .frame(width: 1, height: 40)
                .background(Color.white.opacity(0.3))
            statsItem(value: "\(storage.user.excuseNotes)/30", label: "请假条")
        }
        .padding(20)
        .background(
            RoundedRectangle(cornerRadius: 20)
                .fill(Color.white.opacity(0.15))
        )
        .padding(.horizontal, 20)
    }
    
    // MARK: - 每日随机任务
    
    private var dailyTasksSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("每日任务")
                .dymonFont(size: 18, weight: .bold)
                .foregroundColor(.white)
            
            if storage.user.dailyTasks.isEmpty {
                HStack {
                    Spacer()
                    Text("今日暂无任务")
                        .dymonFont(size: 14)
                        .foregroundColor(.white.opacity(0.4))
                        .padding(.vertical, 16)
                    Spacer()
                }
            } else {
                ForEach(storage.user.dailyTasks) { task in
                    HStack(spacing: 10) {
                        Image(systemName: task.isCompleted ? "checkmark.circle.fill" : "circle")
                            .font(.system(size: 16))
                            .foregroundColor(task.isCompleted ? .green : .white.opacity(0.3))
                        Text(task.description)
                            .dymonFont(size: 14)
                            .foregroundColor(task.isCompleted ? .green.opacity(0.8) : .white.opacity(0.7))
                        Spacer()
                        Image("emoji_coin")
                            .resizable()
                            .frame(width: 14, height: 14)
                        Text("+\(task.coinReward)")
                            .dymonFont(size: 13)
                            .foregroundColor(Color(hex: "FFD700"))
                    }
                    .padding(.vertical, 4)
                }
            }
        }
        .padding(20)
        .background(
            RoundedRectangle(cornerRadius: 20)
                .fill(Color.white.opacity(0.15))
        )
        .padding(.horizontal, 20)
    }
    
    private func statsItem(value: String, label: String) -> some View {
        VStack(spacing: 4) {
            Text(value)
                .dymonFont(size: 22, weight: .bold)
                .foregroundColor(.white)
            Text(label)
                .dymonFont(size: 12)
                .foregroundColor(.white.opacity(0.6))
        }
        .frame(maxWidth: .infinity)
    }
    
    // MARK: - 已购买的装扮（2列，使用商店图标）
    private var purchasedOutfitsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("我的装扮")
                .dymonFont(size: 18, weight: .bold)
                .foregroundColor(.white)
            
            if purchasedOutfits.isEmpty {
                HStack {
                    Spacer()
                    Text("还没有购买装扮，去商店看看吧")
                        .dymonFont(size: 14)
                        .foregroundColor(.white.opacity(0.4))
                        .padding(.vertical, 32)
                    Spacer()
                }
            } else {
                LazyVGrid(
                    columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 2),
                    spacing: 12
                ) {
                    ForEach(purchasedOutfits) { item in
                        outfitCell(item: item)
                    }
                }
            }
        }
        .padding(20)
        .background(
            RoundedRectangle(cornerRadius: 20)
                .fill(Color.white.opacity(0.15))
        )
        .padding(.horizontal, 20)
    }
    
    private func outfitCell(item: ShopItem) -> some View {
        let isEquipped = storage.isItemEquipped(item.id)
        
        return Button(action: {
            shopVM.toggleEquip(item)
            shopVM.refresh()
        }) {
            VStack(spacing: 6) {
                if !item.imageName.isEmpty {
                    Image(item.imageName)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(height: 60)
                } else {
                    Image(systemName: "questionmark")
                        .font(.system(size: 24))
                        .foregroundColor(.white.opacity(0.3))
                        .frame(height: 60)
                }
                
                Text(item.name)
                    .dymonFont(size: 13)
                    .foregroundColor(.white)
                    .lineLimit(1)
                
                if isEquipped {
                    Text("已装备")
                        .dymonFont(size: 10)
                        .foregroundColor(Color(hex: "414625"))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 3)
                        .background(Color(hex: "FFD700"))
                        .cornerRadius(6)
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity)
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(isEquipped ? Color(hex: "FFD700").opacity(0.2) : Color.white.opacity(0.1))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(isEquipped ? Color(hex: "FFD700") : Color.clear, lineWidth: 1.5)
                    )
            )
        }
    }
}

struct ProfileView_Previews: PreviewProvider {
    static var previews: some View {
        ProfileView()
            .environmentObject(DogViewModel())
            .environmentObject(ShopViewModel())
    }
}
