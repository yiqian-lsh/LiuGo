import SwiftUI
import UIKit
import ImageIO

struct AnimatedGIFView: UIViewRepresentable {
    let gifName: String
    @Binding var isPlaying: Bool
    var loop: Bool = false  // 是否循环播放
    var restartToken: Int = 0
    var onPlaybackFinished: (() -> Void)? = nil
    
    func makeCoordinator() -> Coordinator {
        Coordinator()
    }
    
    func makeUIView(context: Context) -> GIFImageView {
        let imageView = GIFImageView(frame: CGRect(x: 0, y: 0, width: 545, height: 545))
        imageView.contentMode = .scaleAspectFit
        imageView.clipsToBounds = true
        imageView.backgroundColor = .clear
        loadGIF(into: imageView)
        return imageView
    }
    
    func updateUIView(_ uiView: GIFImageView, context: Context) {
        if isPlaying {
            let shouldRestart = context.coordinator.lastRestartToken != restartToken || !uiView.isAnimating
            guard shouldRestart else { return }
            
            context.coordinator.lastRestartToken = restartToken
            uiView.stopAnimating()
            uiView.image = uiView.animationImages?.first
            uiView.animationRepeatCount = loop ? 0 : 1  // 0 = 无限循环, 1 = 播放一次
            uiView.startAnimating()
            
            // 非循环动画结束后自动停止
            if !loop {
                let token = restartToken
                DispatchQueue.main.asyncAfter(deadline: .now() + uiView.animationDuration) {
                    if context.coordinator.lastRestartToken == token {
                        self.isPlaying = false
                        onPlaybackFinished?()
                    }
                }
            }
        } else {
            uiView.stopAnimating()
        }
    }
    
    private func loadGIF(into imageView: GIFImageView) {
        guard let url = Bundle.main.url(forResource: gifName, withExtension: "gif"),
              let source = CGImageSourceCreateWithURL(url as CFURL, nil) else {
            #if DEBUG
            print("Failed to load GIF: \(gifName)")
            #endif
            return
        }
        
        let frameCount = CGImageSourceGetCount(source)
        var images: [UIImage] = []
        var totalDuration: TimeInterval = 0
        
        for i in 0..<frameCount {
            guard let cgImage = CGImageSourceCreateImageAtIndex(source, i, nil) else { continue }
            images.append(UIImage(cgImage: cgImage))
            
            let properties = CGImageSourceCopyPropertiesAtIndex(source, i, nil) as? [CFString: Any]
            let delay = (properties?[kCGImagePropertyGIFDictionary] as? [CFString: Any])?[kCGImagePropertyGIFDelayTime] as? TimeInterval ?? 0.1
            totalDuration += delay > 0 ? delay : 0.1
        }
        
        if !images.isEmpty {
            imageView.image = images[0]
            imageView.animationImages = images
            imageView.animationDuration = totalDuration
        }
    }
    
    class Coordinator {
        var lastRestartToken: Int?
    }
}

// 自定义 UIImageView，重写固有内容尺寸以匹配 SwiftUI 的 frame
class GIFImageView: UIImageView {
    override var intrinsicContentSize: CGSize {
        return CGSize(width: 545, height: 545)
    }
}
