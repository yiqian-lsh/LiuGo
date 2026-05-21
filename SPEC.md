# 遛狗App - WalkDog 技术规范

## 项目概述
- **项目名称**: WalkDog
- **Bundle Identifier**: com.walkdog.app
- **核心概念**: 无压力陪伴遛狗时光
- **目标用户**: 养狗人士
- **支持设备**: iPhone

---

## 技术架构

### 框架选择
- **UI**: SwiftUI
- **位置**: CoreLocation
- **运动**: CoreMotion
- **本地存储**: UserDefaults + FileManager (JSON)
- **推送**: UserNotifications

### 项目结构
```
WalkDog/
├── App/
│   └── WalkDogApp.swift
├── Models/
│   ├── Dog.swift
│   ├── User.swift
│   ├── WalkSession.swift
│   ├── Item.swift
│   └── DailyTask.swift
├── Views/
│   ├── MainView.swift
│   ├── WalkingView.swift
│   ├── ShopView.swift
│   ├── SettingsView.swift
│   └── Components/
│       ├── DogView.swift
│       ├── CoinView.swift
│       └── StreakView.swift
├── ViewModels/
│   ├── DogViewModel.swift
│   ├── WalkViewModel.swift
│   └── ShopViewModel.swift
├── Services/
│   ├── LocationService.swift
│   ├── MotionService.swift
│   ├── NotificationService.swift
│   └── StorageService.swift
└── Resources/
    └── Assets.xcassets
```

---

## 核心数据模型

### Dog (狗狗)
```swift
- name: String
- mood: DogMood (happy, neutral, sad, excited)
- lastFedTime: Date?
- outfit: String? // 装扮ID
```

### User (用户)
```swift
- coins: Int // 便便金币
- treats: Int // 零食
- streakDays: Int // 连续签到天数
- lastSignInDate: Date?
- tasksCompletedToday: Int
- dailyTaskGoal: Int // 1-3次
- signInHistory: [Date]
```

### WalkSession (遛狗会话)
```swift
- id: UUID
- startTime: Date
- endTime: Date?
- distance: Double // 米
- isActive: Bool
- checkpoints: [Location]
```

### DogMood 枚举
- `.normal` - 正常行走
- `.sniffing` - 闻嗅（停下）
- `.running` - 奔跑
- `.pooping` - 大便（静止30秒+）
- `.eating` - 进食（投喂）

---

## 界面设计

### 1. 主界面 (MainView)
- 背景: 极简草地/室内场景
- 中央: 可交互的狗狗动画
- 顶部: 零食数量、便便金币数量
- 底部按钮区:
  - 主按钮: "开始遛狗" (绿色)
  - 次按钮: "商店" | "设置"
- 签到入口: 右上角日历图标

### 2. 遛狗界面 (WalkingView)
- 顶部: 遛狗时长、距离
- 中央: 牵狗动画 (根据状态切换)
  - 正常行走: 小狗正常步伐
  - 闻嗅: 小狗低头闻地面
  - 奔跑: 小狗快速奔跑
  - 大便: 小狗蹲下，出现可点击的💩图标
- 底部: 结束遛狗按钮 (需长按)

### 3. 商店界面 (ShopView)
- 两个Tab: 装扮 | 道具
- 装扮: 狗狗衣服/配件
- 道具: 请假条、零食包

### 4. 设置界面 (SettingsView)
- 每日遛狗次数设置 (1-3)
- 提醒时间设置
- 签到提醒开关

---

## 计步规则

### 每日任务
- 每次遛狗需满足:
  - 时长 > 10分钟
  - 距离 > 500米
- 奖励:
  - 完成任务: +5 零食
  - 完成每日全部任务: +10 零食

### 签到机制 (类多邻国)
- 连续签到节点: 1, 3, 7, 14, 30, 60, 100, 365 天
- 宝箱奖励: 便便金币 (数量递增)

---

## 动画资源 (占位符)

### 手机端动画 (SwiftUI)
- 使用 SF Symbols 或简单图形动画
- 可后续替换为序列帧

---

## 下一步开发计划

### Phase 1: 手机端基础 (当前)
- [x] 项目规范
- [ ] Models 定义
- [ ] 主界面 UI
- [ ] 基础导航

### Phase 2: 手机端核心
- [ ] 遛狗计时逻辑
- [ ] 位置追踪
- [ ] 动画状态切换
- [ ] 签到系统

*最后更新: 2026-05-19*
