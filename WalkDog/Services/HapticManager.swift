import UIKit

// MARK: - Haptic Feedback Manager
class HapticManager {
    static let shared = HapticManager()

    // 轻微震动 - 用于按钮点击
    func light() {
        let generator = UIImpactFeedbackGenerator(style: .light)
        generator.prepare()
        generator.impactOccurred()
    }

    // 中等震动 - 用于重要操作
    func medium() {
        let generator = UIImpactFeedbackGenerator(style: .medium)
        generator.prepare()
        generator.impactOccurred()
    }

    // 重震动 - 用于重要成功/失败
    func heavy() {
        let generator = UIImpactFeedbackGenerator(style: .heavy)
        generator.prepare()
        generator.impactOccurred()
    }

    // 成功反馈
    func success() {
        let generator = UINotificationFeedbackGenerator()
        generator.prepare()
        generator.notificationOccurred(.success)
    }

    // 警告反馈
    func warning() {
        let generator = UINotificationFeedbackGenerator()
        generator.prepare()
        generator.notificationOccurred(.warning)
    }

    // 错误反馈
    func error() {
        let generator = UINotificationFeedbackGenerator()
        generator.prepare()
        generator.notificationOccurred(.error)
    }

    // 选择反馈 - 用于选择切换
    func selection() {
        let generator = UISelectionFeedbackGenerator()
        generator.prepare()
        generator.selectionChanged()
    }

    /// 庆祝震动序列：重→中→重→成功通知，渐进式强烈反馈
    func celebration() {
        heavy()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { [self] in
            medium()
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { [self] in
            heavy()
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [self] in
            success()
        }
    }
}
