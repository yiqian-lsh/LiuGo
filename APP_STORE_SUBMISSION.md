# LiuGo App Store 上架填写稿

这份内容用于 App Store Connect。正式提交前可以根据截图和最终功能再微调。

## 基础信息

App 名称：

```text
LiuGo
```

副标题：

```text
无压力遛狗陪伴 App
```

分类建议：

```text
生活
```

年龄分级建议：

```text
4+
```

隐私政策 URL：

```text
https://你的GitHub用户名.github.io/你的仓库名/privacy.html
```

支持 URL：

```text
https://你的GitHub用户名.github.io/你的仓库名/privacy.html
```

如果暂时没有单独支持页面，可以先用隐私政策同一个站点；后面最好补一个支持页面。

## 简介

```text
LiuGo 是一个无压力、陪伴你遛狗的 App。

它不会把每一次出门都变成冰冷的运动 KPI，而是用轻量记录、温柔提醒、签到奖励和狗狗装扮，把日常遛狗变成更容易坚持的小习惯。

你可以记录每次遛狗的时长、距离和路线，在遛狗结束后查看可爱的路线回顾和奖励结果。LiuGo 也会根据你的设置，在合适的时间提醒你带狗狗出门；如果你已经开始遛狗，它会尽量避免重复打扰。

App 内包含签到、每日任务、周挑战、零食、便便金币、请假条和装扮系统。你可以通过遛狗、签到和完成任务获得奖励，再用奖励兑换装扮或道具，让首页里的狗狗变得更有自己的样子。

LiuGo 适合希望轻松记录遛狗、保持陪伴感、又不想被强目标压迫的养狗用户。
```

## 关键词

```text
遛狗,养狗,宠物,狗狗,散步,打卡,签到,提醒,路线记录,宠物陪伴
```

## 促销文本

```text
和狗狗一起轻松出门，记录每一次散步，也把坚持变成一点点奖励。
```

## 版本更新说明

```text
LiuGo 第一版上线：
- 记录遛狗路线、距离和时长
- 支持遛狗提醒和锁屏状态提醒
- 支持签到、每日任务、周挑战和奖励记录
- 支持零食、便便金币、请假条和装扮商店
- 支持可爱的喂食反馈和遛狗结束回顾
```

## App Review 审核备注

中文备注：

```text
LiuGo 是一款遛狗记录与陪伴 App。定位仅在用户主动点击开始遛狗后用于记录路线、距离和时长；用户结束遛狗后会停止定位。通知用于用户设置的遛狗提醒，以及遛狗过程中长时间静止时提醒用户是否结束本次遛狗。

App 不包含第三方广告追踪，不出售用户数据。部分轻量数据会通过 Apple iCloud Key-Value Store 在同一 Apple ID 设备间同步，用于换手机后恢复狗狗设置、金币、零食和装扮状态。
```

英文备注：

```text
LiuGo is a dog-walking companion app. Location is used only after the user manually starts a walk, in order to record the walking route, distance, and duration. Location tracking stops when the user ends the walk. Notifications are used for user-configured walk reminders and for reminding the user to end a walk if the app detects a long stationary period during an active walk.

The app does not include third-party advertising tracking and does not sell user data. Some lightweight data is synced through Apple iCloud Key-Value Store under the same Apple ID, so users can restore dog settings, coins, treats, and outfit states after changing devices.
```

## App 隐私问卷建议填写

以下是根据当前代码和产品设计整理的填写方向。App Store Connect 页面文案可能会调整，但原则不变。

是否收集数据：

```text
是
```

数据类型建议：

```text
位置：精确位置
用户内容或其他数据：App 活动/产品交互相关数据可视实际问卷选择
```

定位数据用途：

```text
App 功能
```

是否与用户身份关联：

```text
如果只存在本机和用户自己的 iCloud，不用于开发者识别具体个人，可选择不与用户身份关联。
```

是否用于追踪：

```text
否
```

是否用于第三方广告：

```text
否
```

是否出售数据：

```text
否
```

重要提醒：

```text
如果未来加入账号系统、服务器、广告 SDK、数据分析 SDK，隐私问卷需要重新更新。
```

## TestFlight 前真机测试清单

```text
1. 删除 App 后重新安装，确认 iCloud 轻量数据是否恢复
2. 首次安装拒绝定位，再去系统设置打开定位
3. 首次安装拒绝通知，再去系统设置打开通知
4. 开始遛狗后锁屏 5-10 分钟，再回到 App 检查路线、距离、时长
5. 遛狗中长时间静止，检查静止提醒是否出现
6. 在通知里点击“结束遛狗”，确认 App 回来后真的结束本次遛狗
7. 完成 2 次以上遛狗，确认每日任务的累计距离/累计时长正确
8. 跨天后检查签到、喂食次数、扭蛋次数、每日任务是否刷新
9. 测试商店购买、装备、个人页装备、请假条上限
10. 测试奖励记录是否完整记录金币和零食来源
```

## GitHub Pages 发布隐私政策

如果使用 GitHub Pages：

```text
1. 把项目推到 GitHub
2. 打开 GitHub 仓库 Settings
3. 找到 Pages
4. Source 选择 Deploy from a branch
5. Branch 选择 main，Folder 选择 /docs
6. 保存后等待 GitHub 生成网页
7. 隐私政策地址通常是：
   https://你的GitHub用户名.github.io/你的仓库名/privacy.html
```

