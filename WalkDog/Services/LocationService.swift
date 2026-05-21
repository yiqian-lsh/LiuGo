import Foundation
import CoreLocation
import Combine

// MARK: - Location Service
class LocationService: NSObject, ObservableObject {
    static let shared = LocationService()
    
    enum TrackingState: Equatable {
        case idle
        case requestingPermission
        case permissionDenied
        case permissionRestricted
        case searching
        case tracking
        case poorSignal
        case locationFailed
        case abnormalDistance
        
        var isVisible: Bool {
            switch self {
            case .idle, .tracking:
                return false
            default:
                return true
            }
        }
        
        var title: String {
            switch self {
            case .idle, .tracking:
                return ""
            case .requestingPermission:
                return "需要定位权限"
            case .permissionDenied, .permissionRestricted:
                return "定位没有打开"
            case .searching:
                return "正在寻找定位"
            case .poorSignal:
                return "定位信号有点弱"
            case .locationFailed:
                return "暂时拿不到定位"
            case .abnormalDistance:
                return "已忽略一次异常距离"
            }
        }
        
        var message: String {
            switch self {
            case .idle, .tracking:
                return ""
            case .requestingPermission:
                return "LiuGo 需要定位来记录路线和距离，只会在遛狗时使用。"
            case .permissionDenied, .permissionRestricted:
                return "打开定位后，才能准确记录这次散步。"
            case .searching:
                return "先慢慢走两步，我在帮你找到更稳定的位置。"
            case .poorSignal:
                return "楼宇或室内可能会影响 GPS，距离会先谨慎计算。"
            case .locationFailed:
                return "可以继续遛，路线恢复后会自动接上。"
            case .abnormalDistance:
                return "刚才的定位跳动太大，已自动过滤，避免距离虚高。"
            }
        }
        
        var canOpenSettings: Bool {
            self == .permissionDenied || self == .permissionRestricted
        }
    }
    
    private var locationManager: CLLocationManager?
    
    @Published var currentLocation: CLLocation?
    @Published var isTracking = false
    @Published var totalDistance: Double = 0
    @Published var currentSpeed: Double = 0
    @Published var authorizationStatus: CLAuthorizationStatus = .notDetermined
    @Published var trackingState: TrackingState = .idle
    
    private var lastLocation: CLLocation?
    
    private override init() {
        // 不初始化任何定位相关的东西
        super.init()
    }
    
    // MARK: - Authorization
    
    /// 懒加载并请求授权
    private func ensureManager() -> CLLocationManager {
        if let mgr = locationManager {
            return mgr
        }
        let mgr = CLLocationManager()
        mgr.delegate = self
        mgr.desiredAccuracy = kCLLocationAccuracyBest
        mgr.distanceFilter = 20
        mgr.activityType = .fitness
        locationManager = mgr
        return mgr
    }
    
    var isAuthorized: Bool {
        authorizationStatus == .authorizedWhenInUse || authorizationStatus == .authorizedAlways
    }
    
    func requestAuthorization() {
        let mgr = ensureManager()
        authorizationStatus = mgr.authorizationStatus
        switch mgr.authorizationStatus {
        case .notDetermined:
            trackingState = .requestingPermission
            mgr.requestWhenInUseAuthorization()
        case .denied:
            trackingState = .permissionDenied
        case .restricted:
            trackingState = .permissionRestricted
        case .authorizedAlways, .authorizedWhenInUse:
            trackingState = .idle
        @unknown default:
            trackingState = .locationFailed
        }
    }
    
    // MARK: - Tracking
    
    private var pendingStart: Bool = false
    /// 启动时间戳，用于忽略冷启动前几秒的漂移数据
    private var trackingStartDate: Date?
    /// 冷启动稳定期（秒），此期间内不累计距离，仅更新 lastLocation
    private let stabilizationPeriod: TimeInterval = 5
    
    func startTracking() {
        let mgr = ensureManager()
        
        switch mgr.authorizationStatus {
        case .notDetermined:
            pendingStart = true
            trackingState = .requestingPermission
            mgr.requestWhenInUseAuthorization()
            return
        case .denied, .restricted:
            trackingState = mgr.authorizationStatus == .denied ? .permissionDenied : .permissionRestricted
            print("Location not authorized — 请在设置中开启定位权限以记录遛狗路线")
            return
        case .authorizedAlways, .authorizedWhenInUse:
            break
        @unknown default:
            return
        }
        
        isTracking = true
        totalDistance = 0
        lastLocation = nil
        currentLocation = nil
        currentSpeed = 0
        trackingState = .searching
        trackingStartDate = Date()
        mgr.allowsBackgroundLocationUpdates = true
        mgr.pausesLocationUpdatesAutomatically = false
        mgr.startUpdatingLocation()
    }
    
    func stopTracking() {
        isTracking = false
        trackingStartDate = nil
        if trackingState != .permissionDenied && trackingState != .permissionRestricted {
            trackingState = .idle
        }
        locationManager?.stopUpdatingLocation()
        locationManager?.allowsBackgroundLocationUpdates = false
    }
    
    // MARK: - Speed Classification
    
    enum SpeedState {
        case stopped
        case walking
        case running
        
        var description: String {
            switch self {
            case .stopped: return "停止"
            case .walking: return "行走"
            case .running: return "奔跑"
            }
        }
    }
    
    func getSpeedState() -> SpeedState {
        if currentSpeed < 0.5 {
            return .stopped
        } else if currentSpeed < 2.5 {
            return .walking
        } else {
            return .running
        }
    }
}

// MARK: - CLLocationManagerDelegate
extension LocationService: CLLocationManagerDelegate {
    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        authorizationStatus = manager.authorizationStatus
        print("Location authorization changed: \(authorizationStatus.rawValue)")
        
        if isAuthorized && pendingStart {
            pendingStart = false
            startTracking()
        } else if authorizationStatus == .denied {
            pendingStart = false
            trackingState = .permissionDenied
        } else if authorizationStatus == .restricted {
            pendingStart = false
            trackingState = .permissionRestricted
        }
    }
    
    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last else { return }
        
        // 室内 GPS 精度通常 50~200m，放宽过滤至 200m 以保证室内也能记录轨迹
        guard location.horizontalAccuracy >= 0 && location.horizontalAccuracy < 200 else {
            if isTracking {
                trackingState = .poorSignal
            }
            return
        }
        
        currentLocation = location
        
        let rawSpeed = location.speed >= 0 ? location.speed : 0
        currentSpeed = rawSpeed
        
        guard isTracking else { return }
        
        // 冷启动前 stabilizationPeriod 秒不累计距离，仅更新位置锚点
        // 目的是避免 GPS 刚启动时的大漂移被误算为位移
        if let startDate = trackingStartDate, Date().timeIntervalSince(startDate) < stabilizationPeriod {
            lastLocation = location
            trackingState = .searching
            return
        }
        
        if let last = lastLocation {
            let distance = location.distance(from: last)
            let seconds = max(location.timestamp.timeIntervalSince(last.timestamp), 1)
            let impliedSpeed = distance / seconds
            
            if distance > 120 && impliedSpeed > 8 {
                trackingState = .abnormalDistance
                lastLocation = location
                return
            }
            
            // 室内场景：精度差 > 100m，漂移大，但走动仍会产生位置变化
            // 放宽累计门槛：精度差时只累加大于 15m 的位移，精度好时大于 5m 就累计
            let accuracyThreshold: Double = location.horizontalAccuracy > 100 ? 15 : 5
            
            if distance > accuracyThreshold {
                totalDistance += distance
                lastLocation = location
                trackingState = .tracking
            } else if distance > 3 {
                // 微小位移（3-15m）：只更新位置不累计距离（减少漂移噪声）
                lastLocation = location
                trackingState = .tracking
            }
            // <3m 的漂移完全忽略
        } else {
            lastLocation = location
            trackingState = .tracking
        }
    }
    
    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        trackingState = .locationFailed
        print("Location error: \(error.localizedDescription)")
    }
}
