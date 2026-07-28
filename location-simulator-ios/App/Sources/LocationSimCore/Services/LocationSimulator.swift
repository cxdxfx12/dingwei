import Foundation
import CoreLocation
import MapKit
import Combine

/// 定位模拟引擎（iOS 原生实现）
/// 在 App 内部提供完整的定位模拟能力
/// 系统级生效需要配合越狱插件或开发者模式
@MainActor
final class LocationSimulator: NSObject, ObservableObject {
    static let shared = LocationSimulator()

    // MARK: - 发布状态
    @Published var simulationState: SimulationState = .idle
    @Published var currentCoordinate: CLLocationCoordinate2D?
    @Published var currentRoute: SimulatedRoute?
    @Published var config: SimulationConfig = SimulationConfig()
    @Published var progress: Double = 0
    @Published var elapsedTime: TimeInterval = 0
    @Published var remainingDistance: CLLocationDistance = 0

    // MARK: - 私有属性
    private let locationManager = CLLocationManager()
    private var simulationTimer: Timer?
    private var waypointIndex: Int = 0
    private var direction: Int = 1      // 1=正向, -1=反向
    private var expandedWaypoints: [CLLocationCoordinate2D] = []
    private var startTime: Date?

    // MARK: - 公共方法

    /// 即时传送到指定坐标
    func teleport(to coordinate: CLLocationCoordinate2D) {
        stopSimulation()
        currentCoordinate = coordinate
        StorageManager.shared.saveLastLocation(lat: coordinate.latitude, lon: coordinate.longitude)
    }

    /// 开始路线模拟
    func startRoute(_ route: SimulatedRoute, config: SimulationConfig? = nil) {
        stopSimulation()

        guard route.waypoints.count >= 2 else { return }

        self.config = config ?? SimulationConfig(mode: .route, speed: 5.0)
        self.currentRoute = route
        self.simulationState = .running
        self.waypointIndex = 0
        self.direction = 1
        self.startTime = Date()

        // 插值展开航点
        expandWaypoints(route)

        // 立即设置第一个位置
        if let first = expandedWaypoints.first {
            currentCoordinate = first
        }

        startTimer()
        StorageManager.shared.saveConfig(self.config)
    }

    /// 暂停
    func pause() {
        guard simulationState == .running else { return }
        simulationState = .paused
        stopTimer()
    }

    /// 恢复
    func resume() {
        guard simulationState == .paused else { return }
        simulationState = .running
        startTimer()
    }

    /// 停止
    func stop() {
        stopTimer()
        simulationState = .idle
        waypointIndex = 0
        progress = 0
        elapsedTime = 0
        remainingDistance = 0
        expandedWaypoints = []
    }

    // MARK: - 私有实现

    private func startTimer() {
        stopTimer()
        let interval = config.updateInterval
        simulationTimer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.tick()
            }
        }
    }

    private func stopTimer() {
        simulationTimer?.invalidate()
        simulationTimer = nil
    }

    private func stopSimulation() {
        stopTimer()
        simulationState = .idle
        waypointIndex = 0
        progress = 0
        elapsedTime = 0
        remainingDistance = 0
    }

    private func tick() {
        guard simulationState == .running,
              !expandedWaypoints.isEmpty else { return }

        let count = expandedWaypoints.count

        // 设置当前位置
        let idx = max(0, min(count - 1, waypointIndex))
        var coord = expandedWaypoints[idx]

        // 添加随机抖动
        if config.jitterRadius > 0 {
            let jitterLat = Double.random(in: -config.jitterRadius...config.jitterRadius) / 111320.0
            let jitterLon = Double.random(in: -config.jitterRadius...config.jitterRadius)
                / (111320.0 * cos(coord.latitude * .pi / 180))
            coord = CLLocationCoordinate2D(
                latitude: coord.latitude + jitterLat,
                longitude: coord.longitude + jitterLon
            )
        }

        currentCoordinate = coord

        // 计算进度
        progress = Double(waypointIndex) / Double(max(count - 1, 1)) * 100
        elapsedTime = Date().timeIntervalSince(startTime ?? Date())

        // 计算剩余距离
        var remaining: CLLocationDistance = 0
        for i in waypointIndex..<(count - 1) {
            let a = CLLocation(latitude: expandedWaypoints[i].latitude, longitude: expandedWaypoints[i].longitude)
            let b = CLLocation(latitude: expandedWaypoints[i+1].latitude, longitude: expandedWaypoints[i+1].longitude)
            remaining += a.distance(from: b)
        }
        remainingDistance = remaining

        // 移动索引
        waypointIndex += direction

        // 到达终点
        if waypointIndex >= count {
            if config.loopEnabled {
                waypointIndex = 0
            } else if config.reverseOnComplete {
                direction = -1
                waypointIndex = count - 2
            } else {
                simulationState = .completed
                stopTimer()
            }
        }
        // 到达起点（反向）
        else if waypointIndex < 0 {
            if config.loopEnabled {
                direction = 1
                waypointIndex = 0
            } else {
                simulationState = .completed
                stopTimer()
            }
        }
    }

    /// 对航点进行插值展开
    private func expandWaypoints(_ route: SimulatedRoute) {
        let original = route.coordinates
        guard original.count >= 2 else {
            expandedWaypoints = original
            return
        }

        var result: [CLLocationCoordinate2D] = [original[0]]

        for i in 1..<original.count {
            let a = CLLocation(latitude: original[i-1].latitude, longitude: original[i-1].longitude)
            let b = CLLocation(latitude: original[i].latitude, longitude: original[i].longitude)
            let dist = a.distance(from: b)
            let steps = max(1, Int(dist / 5.0)) // 每 5 米一个点

            for step in 1...steps {
                let fraction = Double(step) / Double(steps)
                let lat = original[i-1].latitude + (original[i].latitude - original[i-1].latitude) * fraction
                let lon = original[i-1].longitude + (original[i].longitude - original[i-1].longitude) * fraction
                result.append(CLLocationCoordinate2D(latitude: lat, longitude: lon))
            }
        }

        expandedWaypoints = result
    }
}
