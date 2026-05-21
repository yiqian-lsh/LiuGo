import SwiftUI
import CoreLocation

// MARK: - Route Trail View
struct RouteTrailView: View {
    @Environment(\.dismiss) var dismiss
    @EnvironmentObject var walkVM: WalkViewModel
    
    var body: some View {
        ZStack {
            Color(hex: "d5ec26").ignoresSafeArea()
            
            VStack(spacing: 0) {
                topBar
                routeMap
                    .padding(.horizontal, 20)
                    .padding(.top, 16)
                walkStats
                    .padding(.horizontal, 20)
                    .padding(.top, 20)
                Spacer()
                Text(walkVM.isWalking ? "继续遛狗中…" : "本次遛狗路线")
                    .dymonFont(size: 14)
                    .foregroundColor(Color(hex: "414625").opacity(0.4))
                    .padding(.bottom, 32)
                    .font(.system(size: 18))
            }
        }
    }
    
    // MARK: - Top Bar
    private var topBar: some View {
        HStack {
            Button(action: { dismiss() }) {
                Image(systemName: "chevron.left")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(Color(hex: "414625"))
                    .padding(10)
                    .background(Color(hex: "414625").opacity(0.1))
                    .clipShape(Circle())
            }
            Spacer()
            Text("遛狗路线")
                .dymonFont(size: 20, weight: .bold)
                .foregroundColor(Color(hex: "414625"))
            Spacer()
            // 占位，保持对称
            Color.clear
                .frame(width: 38, height: 38)
        }
        .padding(.horizontal, 20)
        .padding(.top, 16)
    }
    
    // MARK: - Route Map
    private var routeMap: some View {
        let raw = getWalkPoints()
        let smoothed = smoothPoints(raw)
        let points = simplifyPoints(smoothed)
        
        return ZStack {
            RoundedRectangle(cornerRadius: 20)
                .fill(Color(hex: "F8F5EF"))
                .shadow(color: Color(hex: "414625").opacity(0.15), radius: 10, y: 4)
            
            if points.isEmpty {
                VStack(spacing: 12) {
                    Image(systemName: "map")
                        .font(.system(size: 50))
                        .foregroundColor(Color(hex: "414625").opacity(0.3))
                    Text("定位中…")
                        .dymonFont(size: 16)
                        .foregroundColor(Color(hex: "414625").opacity(0.5))
                }
            } else {
                GeometryReader { geo in
                    let size = geo.size
                    let pts = normalizePoints(points, to: size)
                    
                    ZStack {
                        // 白色半透明描边（加粗：18pt，轻微曲线）
                        Path { path in
                            guard pts.count >= 2 else { return }
                            path.move(to: pts[0])
                            for i in 1..<pts.count {
                                if i == 1 {
                                    path.addLine(to: pts[i])
                                } else {
                                    let prev = pts[i-1]
                                    let prev2 = pts[i-2]
                                    let cp1 = CGPoint(x: prev2.x + (prev.x - prev2.x) * 0.25, y: prev2.y + (prev.y - prev2.y) * 0.25)
                                    let cp2 = CGPoint(x: pts[i].x - (pts[i].x - prev.x) * 0.25, y: pts[i].y - (pts[i].y - prev.y) * 0.25)
                                    path.addCurve(to: pts[i], control1: cp1, control2: cp2)
                                }
                            }
                        }
                        .stroke(Color.white.opacity(0.4), style: StrokeStyle(lineWidth: 18, lineCap: .round, lineJoin: .round))
                        
                        // 金色主线（变细：6pt，轻微曲线）
                        Path { path in
                            guard pts.count >= 2 else { return }
                            path.move(to: pts[0])
                            for i in 1..<pts.count {
                                if i == 1 {
                                    path.addLine(to: pts[i])
                                } else {
                                    let prev = pts[i-1]
                                    let prev2 = pts[i-2]
                                    let cp1 = CGPoint(x: prev2.x + (prev.x - prev2.x) * 0.25, y: prev2.y + (prev.y - prev2.y) * 0.25)
                                    let cp2 = CGPoint(x: pts[i].x - (pts[i].x - prev.x) * 0.25, y: pts[i].y - (pts[i].y - prev.y) * 0.25)
                                    path.addCurve(to: pts[i], control1: cp1, control2: cp2)
                                }
                            }
                        }
                        .stroke(
                            Color(hex: "FFD700"),
                            style: StrokeStyle(lineWidth: 6, lineCap: .round, lineJoin: .round)
                        )
                        
                        // 起点：白色圆点
                        if let s = pts.first {
                            Circle()
                                .fill(Color.white)
                                .frame(width: 12, height: 12)
                                .overlay(
                                    Circle()
                                        .stroke(Color(hex: "FFD700"), lineWidth: 2)
                                )
                                .position(s)
                        }
                        
                        // 终点：狗狗头像
                        if let e = pts.last, pts.count >= 2 {
                            Image("DogHead")
                                .resizable()
                                .frame(width: 24, height: 24)
                                .position(e)
                        }
                    }
                }
            }
        }
        .aspectRatio(1, contentMode: .fit)
    }
    
    /// 3 点移动平均滤波平滑 GPS 轨迹（仅渲染层，不影响原始数据）
    private func smoothPoints(_ points: [LocationCheckpoint]) -> [LocationCheckpoint] {
        guard points.count >= 3 else { return points }
        var result = [LocationCheckpoint]()
        result.append(points.first!) // 保持起点
        for i in 1..<points.count - 1 {
            let prev = points[i-1]
            let cur = points[i]
            let next = points[i+1]
            let avgLat = (prev.latitude + cur.latitude + next.latitude) / 3.0
            let avgLng = (prev.longitude + cur.longitude + next.longitude) / 3.0
            let smoothed = LocationCheckpoint(
                latitude: avgLat,
                longitude: avgLng,
                timestamp: cur.timestamp,
                speed: cur.speed
            )
            result.append(smoothed)
        }
        result.append(points.last!) // 保持终点
        return result
    }
    
    // MARK: - Walk Stats
    private var walkStats: some View {
        HStack(spacing: 0) {
            statItem(iconName: "WalkDogTimeLogo", value: walkVM.durationString, label: "时长")
            Divider()
                .frame(height: 36)
                .background(Color(hex: "414625").opacity(0.2))
            statItem(iconName: "WalkDogDistanceLogo", value: walkVM.distanceString, label: "距离")
        }
        .padding(20)
        .background(Color.white.opacity(0.6))
        .cornerRadius(20)
    }
    
    // MARK: - Helpers
    private func statItem(iconName: String, value: String, label: String) -> some View {
        VStack(spacing: 4) {
            Image(iconName)
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(width: 24, height: 24)
            Text(value)
                .dymonFont(size: 16, weight: .bold)
                .foregroundColor(Color(hex: "414625"))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(label)
                .dymonFont(size: 11)
                .foregroundColor(Color(hex: "414625").opacity(0.5))
        }
        .frame(maxWidth: .infinity)
    }
    
    private func getWalkPoints() -> [LocationCheckpoint] {
        return walkVM.currentSession?.checkpoints ?? []
    }
    
    /// 道格拉斯-普克算法简化路径点，只保留关键拐点
    private func simplifyPoints(_ points: [LocationCheckpoint], epsilon: Double = 0.00015) -> [LocationCheckpoint] {
        guard points.count > 3 else { return points }
        
        // 找到距离最远的点
        var maxDist: Double = 0
        var maxIdx = 0
        let first = points.first!
        let last = points.last!
        
        for i in 1..<points.count - 1 {
            let d = perpendicularDistance(points[i], first, last)
            if d > maxDist {
                maxDist = d
                maxIdx = i
            }
        }
        
        if maxDist > epsilon {
            let left = Array(points[0...maxIdx])
            let right = Array(points[maxIdx..<points.count])
            let r1 = simplifyPoints(left, epsilon: epsilon)
            let r2 = simplifyPoints(right, epsilon: epsilon)
            return r1.dropLast() + r2
        } else {
            return [first, last]
        }
    }
    
    /// 点到线段的垂直距离（纬度差近似）
    private func perpendicularDistance(_ pt: LocationCheckpoint, _ a: LocationCheckpoint, _ b: LocationCheckpoint) -> Double {
        let dx = b.longitude - a.longitude
        let dy = b.latitude - a.latitude
        if dx == 0 && dy == 0 { return 0 }
        let t = ((pt.longitude - a.longitude) * dx + (pt.latitude - a.latitude) * dy) / (dx * dx + dy * dy)
        let tClamped = max(0, min(1, t))
        let px = a.longitude + tClamped * dx
        let py = a.latitude + tClamped * dy
        return hypot(pt.longitude - px, pt.latitude - py)
    }
    
    /// 将 GPS 坐标归一化到视图尺寸（带边距）
    private func normalizePoints(_ points: [LocationCheckpoint], to size: CGSize) -> [CGPoint] {
        guard !points.isEmpty else { return [] }
        let padding: CGFloat = 24
        
        let lats = points.map { $0.latitude }
        let lngs = points.map { $0.longitude }
        let minLat = lats.min()!
        let maxLat = lats.max()!
        let minLng = lngs.min()!
        let maxLng = lngs.max()!
        
        let latRange = max(maxLat - minLat, 0.00005)
        let lngRange = max(maxLng - minLng, 0.00005)
        
        let drawW = size.width - padding * 2
        let drawH = size.height - padding * 2
        let scale = min(drawW / CGFloat(lngRange), drawH / CGFloat(latRange))
        let offX = (drawW - CGFloat(lngRange) * scale) / 2
        let offY = (drawH - CGFloat(latRange) * scale) / 2
        
        return points.map { pt in
            let x = padding + offX + CGFloat(pt.longitude - minLng) * scale
            let y = padding + offY + CGFloat(maxLat - pt.latitude) * scale
            return CGPoint(x: x, y: y)
        }
    }
}
