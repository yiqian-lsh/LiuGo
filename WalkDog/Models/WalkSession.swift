import Foundation
import CoreLocation

// MARK: - Walk Session
struct WalkSession: Codable, Identifiable {
    let id: UUID
    var startTime: Date
    var endTime: Date?
    var distance: Double // 米
    var isActive: Bool
    var checkpoints: [LocationCheckpoint]
    var milestoneTreatsEarned: Int = 0  // 里程碑奖励零食数
    var dailyTaskCoinsEarned: Int = 0   // 每日任务奖励金币数

    init() {
        self.id = UUID()
        self.startTime = Date()
        self.endTime = nil
        self.distance = 0
        self.isActive = true
        self.checkpoints = []
    }

    // 计算时长 (秒)
    var duration: TimeInterval {
        let end = endTime ?? Date()
        return end.timeIntervalSince(startTime)
    }
    
    // 格式化时长字符串
    var durationString: String {
        let totalSeconds = Int(duration)
        let hours = totalSeconds / 3600
        let minutes = (totalSeconds % 3600) / 60
        let seconds = totalSeconds % 60
        
        if hours > 0 {
            return String(format: "%02d:%02d:%02d", hours, minutes, seconds)
        } else {
            return String(format: "%02d:%02d", minutes, seconds)
        }
    }
    
    // 格式化距离字符串
    var distanceString: String {
        if distance >= 1000 {
            return String(format: "%.2f km", distance / 1000)
        } else {
            return String(format: "%.0f m", distance)
        }
    }
    
    // 任务是否完成 (时长>5分钟 且 距离>200米)
    // 注意：仅在遛狗结束后（endTime != nil）才判定，
    // 避免遛狗过程中 computed property 误认为已完成
    var isTaskCompleted: Bool {
        guard let actualEnd = endTime else { return false }
        let actualDuration = actualEnd.timeIntervalSince(startTime)
        return actualDuration > 5 * 60 && distance > 200
    }

    /// 此次遛狗获得的零食总数（仅里程碑奖励）
    var totalTreatsEarned: Int {
        guard isTaskCompleted else { return 0 }
        return milestoneTreatsEarned
    }
}

// MARK: - Location Checkpoint
struct LocationCheckpoint: Codable {
    let latitude: Double
    let longitude: Double
    let timestamp: Date
    let speed: Double // m/s
    
    init(location: CLLocation) {
        self.latitude = location.coordinate.latitude
        self.longitude = location.coordinate.longitude
        self.timestamp = location.timestamp
        self.speed = max(0, location.speed)
    }
    
    /// 手动构造（用于渲染层平滑滤波）
    init(latitude: Double, longitude: Double, timestamp: Date, speed: Double) {
        self.latitude = latitude
        self.longitude = longitude
        self.timestamp = timestamp
        self.speed = speed
    }
    
    var clLocation: CLLocation {
        CLLocation(latitude: latitude, longitude: longitude)
    }
}
