import SwiftUI

// MARK: - Custom Font Helper
enum DymonFont {
    static let fontName = "Dymon-ShouXieTi"
    
    // 创建自定义字体（支持 size 和 weight）
    static func font(size: CGFloat, weight: Font.Weight = .regular) -> Font {
        if let uiFont = UIFont(name: fontName, size: size) {
            return Font(uiFont)
        } else {
            #if DEBUG
            print("Warning: Custom font '\(fontName)' not found, using system font")
            #endif
            return .system(size: size, weight: weight)
        }
    }
}

// MARK: - View Extension for Easy Font Usage
extension View {
    func dymonFont(size: CGFloat, weight: Font.Weight = .regular) -> some View {
        self.font(DymonFont.font(size: size, weight: weight))
    }
}
