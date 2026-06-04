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
    @Published var lastCredibleMovementAt: Date?
    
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
    private var hasPostStartupAnchor = false
    /// 冷启动稳定期（秒），此期间内不累计距离，仅更新 lastLocation
    private let stabilizationPeriod: TimeInterval = 8
    private let maxLocationAge: TimeInterval = 12
    private let maxAcceptedHorizontalAccuracy: CLLocationAccuracy = 100
    private let maxStartupHorizontalAccuracy: CLLocationAccuracy = 65
    private let maxCredibleStepDistance: CLLocationDistance = 250
    private let maxCredibleWalkingSpeed: CLLocationSpeed = 6
    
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
            #if DEBUG
            print("Location not authorized — 请在设置中开启定位权限以记录遛狗路线")
            #endif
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
        lastCredibleMovementAt = Date()
        trackingState = .searching
        trackingStartDate = Date()
        hasPostStartupAnchor = false
        mgr.allowsBackgroundLocationUpdates = true
        mgr.pausesLocationUpdatesAutomatically = false
        mgr.startUpdatingLocation()
    }
    
    func stopTracking() {
        isTracking = false
        trackingStartDate = nil
        hasPostStartupAnchor = false
        if trackingState != .permissionDenied && trackingState != .permissionRestricted {
            trackingState = .idle
        }
        locationManager?.stopUpdatingLocation()
        locationManager?.allowsBackgroundLocationUpdates = false
    }
    
    private func isStaleLocation(_ location: CLLocation) -> Bool {
        if abs(Date().timeIntervalSince(location.timestamp)) > maxLocationAge {
            return true
        }
        if let startDate = trackingStartDate,
           location.timestamp < startDate.addingTimeInterval(-2) {
            return true
        }
        return false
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
        #if DEBUG
        print("Location authorization changed: \(authorizationStatus.rawValue)")
        #endif
        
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
        
        guard !isStaleLocation(location) else {
            if isTracking {
                trackingState = .searching
            }
            return
        }
        
        guard location.horizontalAccuracy >= 0 && location.horizontalAccuracy <= maxAcceptedHorizontalAccuracy else {
            if isTracking {
                trackingState = .poorSignal
            }
            return
        }

        let rawSpeed = location.speed >= 0 ? location.speed : 0
        currentSpeed = rawSpeed
        
        guard isTracking else { return }
        
        // 冷启动前 stabilizationPeriod 秒不累计距离，仅更新位置锚点
        // 目的是避免 GPS 刚启动时的大漂移被误算为位移
        if let startDate = trackingStartDate, Date().timeIntervalSince(startDate) < stabilizationPeriod {
            if location.horizontalAccuracy <= maxStartupHorizontalAccuracy {
                lastLocation = location
                currentLocation = location
                trackingState = .searching
            } else {
                trackingState = .poorSignal
            }
            return
        }

        if !hasPostStartupAnchor {
            lastLocation = location
            currentLocation = location
            hasPostStartupAnchor = true
            trackingState = .tracking
            return
        }
        
        if let last = lastLocation {
            let distance = location.distance(from: last)
            let seconds = max(location.timestamp.timeIntervalSince(last.timestamp), 1)
            let impliedSpeed = distance / seconds
            let accuracyAllowance = max(location.horizontalAccuracy + last.horizontalAccuracy, 20)
            let isLargeJump = distance > max(maxCredibleStepDistance, accuracyAllowance * 3)
            let isTooFastForWalk = distance > 80 && impliedSpeed > maxCredibleWalkingSpeed
            
            if isLargeJump || isTooFastForWalk {
                trackingState = .abnormalDistance
                return
            }
            
            let accuracyThreshold = max(8, min(25, location.horizontalAccuracy * 0.25))
            
            if distance > accuracyThreshold {
                totalDistance += distance
                lastLocation = location
                currentLocation = location
                lastCredibleMovementAt = Date()
                trackingState = .tracking
            } else if distance > 3 {
                // 微小位移（3-15m）：只更新位置不累计距离（减少漂移噪声）
                lastLocation = location
                currentLocation = location
                trackingState = .tracking
            }
            // <3m 的漂移完全忽略
        } else {
            lastLocation = location
            currentLocation = location
            trackingState = .tracking
        }
    }
    
    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        trackingState = .locationFailed
        #if DEBUG
        print("Location error: \(error.localizedDescription)")
        #endif
    }
}
