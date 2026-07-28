import Foundation
import CoreLocation
import MapKit

// MARK: - 收藏地点
struct FavoriteLocation: Identifiable, Codable, Equatable {
    var id: String = UUID().uuidString
    var name: String
    var latitude: Double
    var longitude: Double
    var icon: String = "📍"
    var createdAt: Date = Date()

    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }

    var clLocation: CLLocation {
        CLLocation(latitude: latitude, longitude: longitude)
    }
}

// MARK: - 路线
struct SimulatedRoute: Identifiable, Codable {
    var id: String = UUID().uuidString
    var name: String
    var waypoints: [RouteWaypoint]
    var createdAt: Date = Date()

    var coordinates: [CLLocationCoordinate2D] {
        waypoints.map { $0.coordinate }
    }

    var totalDistance: CLLocationDistance {
        guard waypoints.count >= 2 else { return 0 }
        var distance: CLLocationDistance = 0
        for i in 1..<waypoints.count {
            let prev = waypoints[i-1].clLocation
            let curr = waypoints[i].clLocation
            distance += prev.distance(from: curr)
        }
        return distance
    }

    struct RouteWaypoint: Identifiable, Codable {
        var id: String = UUID().uuidString
        var latitude: Double
        var longitude: Double
        var name: String?

        var coordinate: CLLocationCoordinate2D {
            CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
        }

        var clLocation: CLLocation {
            CLLocation(latitude: latitude, longitude: longitude)
        }
    }
}

// MARK: - 模拟配置
struct SimulationConfig: Codable {
    enum SimulationMode: String, Codable, CaseIterable {
        case teleport = "即时传送"
        case route = "路线移动"
        case patrol = "往返巡逻"
        case circle = "圆形绕圈"
    }

    var mode: SimulationMode = .teleport
    var speed: Double = 5.0          // m/s
    var updateInterval: TimeInterval = 1.0
    var loopEnabled: Bool = false
    var reverseOnComplete: Bool = false
    var jitterRadius: Double = 0.0   // 随机抖动 (米)

    var speedDisplayName: String {
        let kmh = speed * 3.6
        switch speed {
        case 0...2.0:  return "🚶 步行 \(String(format: "%.0f", kmh))km/h"
        case 2.0...6.0: return "🏃 跑步 \(String(format: "%.0f", kmh))km/h"
        case 6.0...20.0: return "🚗 开车 \(String(format: "%.0f", kmh))km/h"
        default: return "🚄 高速 \(String(format: "%.0f", kmh))km/h"
        }
    }
}

// MARK: - 模拟状态
enum SimulationState: String, Codable {
    case idle = "待机"
    case running = "运行中"
    case paused = "已暂停"
    case completed = "已完成"

    var systemImage: String {
        switch self {
        case .idle: return "circle"
        case .running: return "play.circle.fill"
        case .paused: return "pause.circle.fill"
        case .completed: return "checkmark.circle.fill"
        }
    }
}

// MARK: - 搜索结果
struct SearchResultItem: Identifiable, Equatable {
    var id: String = UUID().uuidString
    var name: String
    var subtitle: String?
    var latitude: Double
    var longitude: Double
    var placemark: MKPlacemark?

    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }

    static func == (lhs: SearchResultItem, rhs: SearchResultItem) -> Bool {
        lhs.id == rhs.id
    }
}
