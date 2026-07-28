import SwiftUI

/// 设置界面
struct SettingsScreen: View {
    @StateObject private var simulator = LocationSimulator.shared
    @AppStorage("defaultSpeed") private var defaultSpeed: Double = 5.0
    @AppStorage("enableJitter") private var enableJitter = false
    @AppStorage("jitterRadius") private var jitterRadius: Double = 10.0

    var body: some View {
        NavigationStack {
            Form {
                // MARK: 模拟设置
                Section {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("默认速度")
                            .font(.subheadline)

                        HStack {
                            ForEach(speedPresets, id: \.value) { preset in
                                SpeedPresetButton(
                                    label: preset.label,
                                    value: preset.value,
                                    isSelected: defaultSpeed == preset.value,
                                    action: { defaultSpeed = preset.value }
                                )
                            }
                        }

                        VStack(spacing: 4) {
                            Slider(value: $defaultSpeed, in: 0.5...80, step: 0.5)
                            HStack {
                                Text("0.5 m/s")
                                    .font(.caption2)
                                    .foregroundColor(.secondary)
                                Spacer()
                                Text(String(format: "%.1f m/s (%.0f km/h)", defaultSpeed, defaultSpeed * 3.6))
                                    .font(.caption)
                                    .foregroundColor(.blue)
                                    .fontWeight(.medium)
                                Spacer()
                                Text("80 m/s")
                                    .font(.caption2)
                                    .foregroundColor(.secondary)
                            }
                        }
                    }

                    Toggle("随机抖动", isOn: $enableJitter)
                    if enableJitter {
                        HStack {
                            Text("抖动范围")
                            Spacer()
                            Text("\(Int(jitterRadius))m")
                                .foregroundColor(.secondary)
                            Slider(value: $jitterRadius, in: 1...50, step: 1)
                                .frame(width: 100)
                        }
                    }
                } header: {
                    Label("定位模拟", systemImage: "location.fill")
                }

                // MARK: 关于
                Section {
                    LabeledContent("版本") {
                        Text("1.0.0")
                            .foregroundColor(.secondary)
                    }
                    LabeledContent("平台") {
                        Text("iOS 16+")
                            .foregroundColor(.secondary)
                    }
                } header: {
                    Label("关于", systemImage: "info.circle")
                }

                // MARK: 工作原理说明
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("📱 App 内模拟")
                            .font(.subheadline)
                            .fontWeight(.semibold)
                        Text("本 App 可以在自身内部模拟定位，适用于测试本 App 内的定位功能。")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }

                    Divider()

                    VStack(alignment: .leading, spacing: 8) {
                        Text("🔓 系统级模拟（需越狱）")
                            .font(.subheadline)
                            .fontWeight(.semibold)
                        Text("安装配套越狱插件后，可以修改所有 App 读取的 GPS 定位数据。这才是真正的系统级定位修改。")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }

                    Divider()

                    VStack(alignment: .leading, spacing: 8) {
                        Text("💻 开发者模式（需 Mac）")
                            .font(.subheadline)
                            .fontWeight(.semibold)
                        Text("通过 USB 连接 Mac 后，使用 LocationSim Desktop 可以设置系统级模拟定位，适用于所有 App。")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                } header: {
                    Label("工作原理", systemImage: "questionmark.circle")
                }

                // MARK: 免责声明
                Section {
                    Text("本工具仅供开发者进行定位功能测试、隐私保护研究等合法用途。禁止用于欺骗外卖/网约车平台、游戏作弊等违反服务条款的行为。使用者需自行承担所有责任。")
                        .font(.caption)
                        .foregroundColor(.secondary)
                } header: {
                    Label("免责声明", systemImage: "exclamationmark.shield")
                }
            }
            .navigationTitle("⚙️ 设置")
        }
    }
}

// MARK: - 速度预设按钮
struct SpeedPresetButton: View {
    let label: String
    let value: Double
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(label)
                .font(.caption)
                .fontWeight(isSelected ? .bold : .regular)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(isSelected ? Color.blue : Color.secondary.opacity(0.15))
                .foregroundColor(isSelected ? .white : .primary)
                .clipShape(Capsule())
        }
    }
}

private let speedPresets: [(label: String, value: Double)] = [
    ("🚶 步行", 1.4),
    ("🏃 跑步", 4.0),
    ("🚗 开车", 12.0),
    ("🚄 高铁", 80.0),
]
