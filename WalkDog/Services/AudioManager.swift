import AVFoundation

// MARK: - 音效播放管理器
class AudioManager {
    static let shared = AudioManager()
    private var players: [String: AVAudioPlayer] = [:]
    
    private init() {
        setupAudioSession()
        preload()
    }
    
    private func setupAudioSession() {
        try? AVAudioSession.sharedInstance().setCategory(.ambient, mode: .default, options: .mixWithOthers)
        try? AVAudioSession.sharedInstance().setActive(true)
    }
    
    private func preload() {
        let sounds = ["eating", "collect-points"]
        for name in sounds {
            guard let url = Bundle.main.url(forResource: name, withExtension: "mp3") else {
                #if DEBUG
                print("AudioManager: 找不到 \(name).mp3")
                #endif
                continue
            }
            if let player = try? AVAudioPlayer(contentsOf: url) {
                player.prepareToPlay()
                players[name] = player
            }
        }
    }
    
    func play(_ name: String) {
        guard let player = players[name] else {
            #if DEBUG
            print("AudioManager: 未预加载音效: \(name)")
            #endif
            return
        }
        player.volume = 0.3
        player.currentTime = 0
        player.play()
    }
}
