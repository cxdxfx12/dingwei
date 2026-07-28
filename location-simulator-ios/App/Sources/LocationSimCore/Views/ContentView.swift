import SwiftUI
import MapKit

/// 主界面 - 底部Tab导航
public struct ContentView: View {
    @StateObject private var simulator = LocationSimulator.shared
    @State private var selectedTab = 0
    @State private var showSettings = false

    public init() {}

    public var body: some View {
        ZStack {
            TabView(selection: $selectedTab) {
                // Tab 1: 地图
                MapScreen()
                    .tabItem {
                        Label("地图", systemImage: "map.fill")
                    }
                    .tag(0)

                // Tab 2: 收藏
                FavoritesScreen()
                    .tabItem {
                        Label("收藏", systemImage: "star.fill")
                    }
                    .tag(1)

                // Tab 3: 路线
                RoutesScreen()
                    .tabItem {
                        Label("路线", systemImage: "point.topleft.down.to.point.bottomright.curvepath.fill")
                    }
                    .tag(2)

                // Tab 4: 设置
                SettingsScreen()
                    .tabItem {
                        Label("设置", systemImage: "gearshape.fill")
                    }
                    .tag(3)
            }
            .tint(.blue)

            // 悬浮状态指示器
            VStack {
                Spacer()
                if simulator.simulationState != .idle {
                    SimulationStatusBar()
                        .padding(.horizontal)
                        .padding(.bottom, 88)
                }
            }
        }
        .preferredColorScheme(.dark)
    }
}

// MARK: - 模拟状态悬浮条
struct SimulationStatusBar: View {
    @StateObject private var simulator = LocationSimulator.shared

    var body: some View {
        HStack(spacing: 12) {
            // 状态图标
            Image(systemName: simulator.simulationState.systemImage)
                .foregroundColor(statusColor)
                .font(.title3)

            // 进度条
            VStack(alignment: .leading, spacing: 4) {
                Text(simulator.simulationState.rawValue)
                    .font(.caption)
                    .fontWeight(.semibold)
                    .foregroundColor(statusColor)

                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(.white.opacity(0.2))
                            .frame(height: 4)
                        Capsule()
                            .fill(statusColor)
                            .frame(width: geo.size.width * simulator.progress / 100, height: 4)
                    }
                }
                .frame(height: 4)
            }

            // 时间/距离
            VStack(alignment: .trailing, spacing: 2) {
                Text(formatTime(simulator.elapsedTime))
                    .font(.caption2)
                    .foregroundColor(.secondary)
                Text(formatDistance(simulator.remainingDistance))
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }

            // 暂停/停止按钮
            HStack(spacing: 8) {
                Button {
                    if simulator.simulationState == .running {
                        simulator.pause()
                    } else {
                        simulator.resume()
                    }
                } label: {
                    Image(systemName: simulator.simulationState == .paused ? "play.fill" : "pause.fill")
                        .font(.caption)
                        .padding(8)
                        .background(.ultraThinMaterial)
                        .clipShape(Circle())
                }

                Button {
                    simulator.stop()
                } label: {
                    Image(systemName: "stop.fill")
                        .font(.caption)
                        .padding(8)
                        .background(.ultraThinMaterial)
                        .clipShape(Circle())
                        .foregroundColor(.red)
                }
            }
        }
        .padding(12)
        .background(.regularMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .shadow(color: .black.opacity(0.3), radius: 10)
    }

    private var statusColor: Color {
        switch simulator.simulationState {
        case .idle: return .secondary
        case .running: return .green
        case .paused: return .orange
        case .completed: return .blue
        }
    }

    private func formatTime(_ seconds: TimeInterval) -> String {
        let m = Int(seconds) / 60
        let s = Int(seconds) % 60
        return String(format: "%d:%02d", m, s)
    }

    private func formatDistance(_ meters: CLLocationDistance) -> String {
        if meters < 1000 {
            return "\(Int(meters))m"
        }
        return String(format: "%.1fkm", meters / 1000)
    }
}
