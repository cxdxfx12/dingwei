# LocationSim 开发文档

> 跨平台 iOS 定位模拟工具集 — 完整开发、构建、部署指南

---

## 目录

1. [项目概览](#1-项目概览)  
2. [技术架构](#2-技术架构)  
3. [环境准备](#3-环境准备)  
4. [项目结构](#4-项目结构)  
5. [macOS 桌面端开发](#5-macos-桌面端开发)  
6. [iOS App 开发](#6-ios-app-开发)  
7. [越狱插件开发](#7-越狱插件开发)  
8. [API 参考](#8-api-参考)  
9. [构建与打包](#9-构建与打包)  
10. [部署指南](#10-部署指南)  
11. [常见问题](#11-常见问题)  
12. [贡献规范](#12-贡献规范)  

---

## 1. 项目概览

### 1.1 定位模拟方案矩阵

```
                    ┌─────────────────────────────────┐
                    │      LocationSim 项目集           │
                    └──────────────┬──────────────────┘
                                   │
          ┌────────────────────────┼────────────────────────┐
          │                        │                        │
          ▼                        ▼                        ▼
┌──────────────────┐  ┌──────────────────────┐  ┌──────────────────┐
│ macOS Desktop    │  │ iOS App (侧载)       │  │ 越狱插件 (deb)   │
│ (Electron+Python)│  │ (SwiftUI+MapKit)     │  │ (Theos/C+Logos)  │
├──────────────────┤  ├──────────────────────┤  ├──────────────────┤
│ 需要 Mac         │  │ 需要 Mac + Apple ID  │  │ 需要越狱设备     │
│ iOS 开发者模式   │  │ 无需越狱             │  │ 无需 Mac (安装后)│
│ 系统级效果 ✅    │  │ App内效果 ⚠️         │  │ 系统级效果 ✅    │
│ USB 连接         │  │ 7天重签 (免费)       │  │ 永久有效         │
└──────────────────┘  └──────────────────────┘  └──────────────────┘
```

### 1.2 适用场景

| 场景 | 推荐方案 | 原因 |
|------|---------|------|
| App 开发者测试定位功能 | macOS Desktop | 开发阶段自然连着 Mac |
| 普通用户偶尔修改定位 | iOS App (侧载) | 无需越狱，简单 |
| 长期、频繁修改定位 | 越狱插件 | 系统级，随时可用 |
| 企业/批量设备管理 | macOS Desktop | 可脚本化批量操作 |

### 1.3 技术选型

| 层 | 技术 | 选型理由 |
|---|------|---------|
| **桌面 UI** | React 18 + Vite | 热重载开发体验，生态丰富 |
| **桌面壳** | Electron 32 | 跨平台，托盘管理，原生体验 |
| **地图** | Leaflet + OSM | 免费，无 API Key，暗色主题 |
| **后端** | Python FastAPI | 与 pymobiledevice3 无缝集成 |
| **设备通信** | pymobiledevice3 5.x | Apple 官方协议完整实现 |
| **iOS UI** | SwiftUI + MapKit | 原生性能，iOS 16+ 新特性 |
| **越狱框架** | Cydia Substrate | Hook CoreLocation 系统服务 |
| **实时通信** | WebSocket | 双向推送，低延迟状态同步 |

---

## 2. 技术架构

### 2.1 macOS 桌面端架构

```
┌──────────────────────────────────────────────────┐
│                  Electron Shell                   │
│  ┌────────────────┐  ┌────────────────────────┐  │
│  │   Main Process │  │   Renderer Process     │  │
│  │   - 窗口管理    │  │   - React App          │  │
│  │   - 系统托盘    │  │   - Leaflet Map        │  │
│  │   - 后端保活    │  │   - WebSocket Client   │  │
│  │   - IPC 桥接   │  │   - REST API Client    │  │
│  └───────┬────────┘  └───────────┬────────────┘  │
│          │                       │                │
└──────────┼───────────────────────┼────────────────┘
           │ spawn                 │ HTTP/WS
           ▼                       ▼
┌──────────────────────────────────────────────────┐
│              Python Backend (FastAPI)              │
│  ┌──────────────┐ ┌───────────┐ ┌─────────────┐  │
│  │ DeviceManager│ │LocationSim│ │ GPXParser    │  │
│  │ - 设备扫描    │ │ - 传送模式 │ │ - XML 解析   │  │
│  │ - USB/WiFi   │ │ - 路线回放 │ │ - Haversine  │  │
│  │ - 状态管理    │ │ - 循环巡逻 │ │ - 导入/导出  │  │
│  └──────┬───────┘ └─────┬─────┘ └─────────────┘  │
│         │               │                         │
│         └───────┬───────┘                         │
│                 ▼                                 │
│         pymobiledevice3                           │
│         (usbmux + DVTService)                     │
└─────────────────┬────────────────────────────────┘
                  │ USB / WiFi
                  ▼
┌──────────────────────────────────────────────────┐
│               iOS Device                          │
│  ┌──────────────────────────────────────────┐    │
│  │  Developer Mode Enabled                   │    │
│  │  com.apple.dt.simulatelocation service    │    │
│  │      ↓ set_location(lat, lon)             │    │
│  │  System GPS Data Source ← [FAKED]         │    │
│  │      ↓                                    │    │
│  │  All Apps: 地图/微信/外卖/打车...          │    │
│  └──────────────────────────────────────────┘    │
└──────────────────────────────────────────────────┘
```

### 2.2 iOS 越狱插件架构

```
┌──────────────────────────────────────────────────┐
│              iOS System (Jailbroken)               │
│                                                    │
│  Settings App                                      │
│  └─ LocationFaker Preference Pane                  │
│     └─ 读写 com.locationsim.locationfaker plist    │
│                                                    │
│  Cydia Substrate (MobileSubstrate)                 │
│  └─ 加载 LocationFaker.dylib                       │
│     └─ Filter: locationd, SpringBoard              │
│                                                    │
│  locationd (定位守护进程)                            │
│  └─ [HOOKED] CLLocation.coordinate                 │
│  └─ [HOOKED] CLLocationManagerDelegate             │
│     └─ 返回 UserDefaults 中配置的伪造坐标           │
│                                                    │
│  All Apps → CoreLocation API                       │
│  └─ 读取到的 GPS 坐标 = 伪造坐标                    │
└──────────────────────────────────────────────────┘
```

### 2.3 数据流

```
用户操作地图
    │
    ▼
React Component (onMapClick)
    │
    ▼
API Client (teleport/startRoute)
    │
    ▼
FastAPI Endpoint (/api/location/*)
    │
    ├──→ WebSocket Broadcast (实时推送状态)
    │
    ▼
DeviceManager.simulate_location()
    │
    ▼
pymobiledevice3 DVTService.set_location()
    │
    ▼
iOS Device (系统级定位替换)
```

---

## 3. 环境准备

### 3.1 macOS 桌面端开发环境

| 工具 | 版本 | 安装方式 |
|------|------|---------|
| **Python** | ≥ 3.9 | `brew install python@3.12` |
| **Node.js** | ≥ 18 LTS | `brew install node` 或 nvm |
| **Xcode** | ≥ 15.0 | App Store |
| **Xcode CLT** | 对应 Xcode | `xcode-select --install` |
| **pip** | 最新 | `python3 -m pip install --upgrade pip` |
| **npm** | 随 Node | - |

```bash
# 一键安装所有依赖
git clone <repo>
cd location-simulator

# Python 后端依赖
cd backend
python3 -m venv venv
source venv/bin/activate
pip install -r requirements.txt

# 前端依赖
cd ../frontend
npm install

# Electron 依赖
cd ..
npm install
```

### 3.2 iOS App 开发环境

| 工具 | 版本 | 安装方式 |
|------|------|---------|
| **macOS** | ≥ 13 Ventura | - |
| **Xcode** | ≥ 15.0 | App Store |
| **XcodeGen** | ≥ 2.40 | `brew install xcodegen` |
| **iOS 设备** | ≥ iOS 16.0 | - |
| **Apple ID** | 免费账号即可 | appleid.apple.com |

### 3.3 越狱插件开发环境

| 工具 | 版本 | 安装方式 |
|------|------|---------|
| **macOS** | ≥ 12 Monterey | - |
| **Theos** | latest | `bash -c "$(curl -fsSL https://raw.githubusercontent.com/theos/theos/master/bin/install-theos)"` |
| **Xcode CLT** | - | `xcode-select --install` |
| **ldid** | ≥ 2 | `brew install ldid` |
| **dpkg** | - | `brew install dpkg` |

---

## 4. 项目结构

### 4.1 macOS 桌面端 (`location-simulator/`)

```
location-simulator/
├── backend/                        # Python 后端
│   ├── server.py                   # FastAPI 入口 (REST + WebSocket)
│   ├── device_manager.py           # iOS 设备发现与通信
│   ├── location_sim.py             # 定位模拟引擎
│   ├── gpx_parser.py               # GPX 标准解析/生成
│   ├── requirements.txt            # Python 依赖
│   └── favorites.json              # 收藏数据 (运行时生成)
│
├── frontend/                       # React 前端
│   ├── src/
│   │   ├── App.jsx                 # 主组件 (状态管理中心)
│   │   ├── main.jsx                # ReactDOM 入口
│   │   ├── components/
│   │   │   ├── MapView.jsx         # Leaflet 地图 (暗色主题)
│   │   │   ├── SearchBar.jsx       # Nominatim 地理编码搜索
│   │   │   ├── DevicePanel.jsx     # 设备列表 + 状态指示
│   │   │   ├── RouteSimulator.jsx  # 路线控制 (速度/进度/按钮)
│   │   │   ├── Favorites.jsx       # 收藏夹 CRUD
│   │   │   ├── GPXUploader.jsx     # GPX 文件导入/导出
│   │   │   └── StatusBar.jsx       # 底部连接状态栏
│   │   ├── hooks/
│   │   │   └── useWebSocket.js     # WebSocket 连接管理 (自动重连)
│   │   ├── utils/
│   │   │   ├── api.js              # Axios REST API 封装
│   │   │   └── debounce.js         # 防抖工具
│   │   └── styles/
│   │       └── global.css          # iOS 风格暗色主题
│   ├── index.html
│   ├── vite.config.js              # Vite 配置 + API 代理
│   └── package.json
│
├── electron/                       # Electron 桌面壳
│   ├── main.js                     # 主进程 (窗口/托盘/后端管理)
│   ├── preload.js                  # IPC 桥接 (contextBridge)
│   └── entitlements.mac.plist      # macOS 安全授权
│
├── package.json                    # 根配置 (构建/打包/脚本)
├── README.md                       # 使用文档
└── .gitignore
```

### 4.2 iOS 端 (`location-simulator-ios/`)

```
location-simulator-ios/
├── App/                                    # iOS App (SwiftUI)
│   ├── Package.swift                       # SwiftPM 定义
│   ├── project.yml                         # XcodeGen 项目配置
│   └── Sources/LocationSimCore/
│       ├── LocationSimApp.swift            # @main 入口
│       ├── Info.plist                      # App 配置 (权限/样式)
│       ├── Models/
│       │   └── LocationModels.swift        # 数据模型定义
│       │       ├── FavoriteLocation        # 收藏地点
│       │       ├── SimulatedRoute          # 模拟路线
│       │       ├── SimulationConfig        # 模拟配置
│       │       └── SearchResultItem        # 搜索结果
│       ├── Services/
│       │   ├── LocationSimulator.swift     # 核心模拟引擎
│       │   │   ├── teleport()              # 即时传送
│       │   │   ├── startRoute()            # 路线模拟
│       │   │   ├── pause()/resume()/stop() # 播放控制
│       │   │   └── expandWaypoints()       # 航点插值
│       │   ├── StorageManager.swift        # UserDefaults 持久化
│       │   └── GPXParser.swift             # XML GPX 解析/生成
│       └── Views/
│           ├── ContentView.swift           # 主Tab导航+状态悬浮条
│           ├── MapScreen.swift             # MapKit 交互地图
│           ├── FavoritesScreen.swift        # 收藏夹管理
│           ├── RoutesScreen.swift           # 路线/GXP 管理
│           └── SettingsScreen.swift         # 配置/说明
│
├── tweak/                                   # 越狱插件 (Theos)
│   ├── Tweak.c                              # 纯C版 Hook (推荐)
│   │   └── constructor: method swizzling CLLocation.coordinate
│   ├── Tweak.x                              # Logos版 Hook (需要Theos预处理)
│   │   └── %hook CLLocation / CLLocationManagerDelegate
│   ├── LocationFaker.plist                  # Substrate 注入过滤
│   ├── Resources/LocationFaker.plist        # 设置面板布局
│   ├── Preferences.m                        # 设置面板 Controller
│   ├── Makefile                             # Theos 构建规则
│   └── control                              # deb 包元数据
│
├── scripts/
│   ├── build_deb.sh                         # 一键编译+打包 .deb
│   ├── build_ios_app.sh                     # Xcode 构建指南
│   ├── build_tweak.sh                       # Theos 构建指南
│   └── exportOptions.plist                  # IPA 导出配置
│
├── install.sh                               # 超一键：编译+打包+安装
├── README.md                                # 使用文档
└── .gitignore
```

### 4.3 关键文件依赖关系

```
LocationSimApp.swift
    └── ContentView.swift
        ├── MapScreen.swift
        │   └── LocationSimulator.swift (ObservableObject)
        ├── FavoritesScreen.swift
        │   └── StorageManager.swift (UserDefaults)
        ├── RoutesScreen.swift
        │   ├── GPXParser.swift
        │   └── StorageManager.swift
        └── SettingsScreen.swift
            └── LocationSimulator.swift
```

---

## 5. macOS 桌面端开发

### 5.1 启动开发环境

```bash
cd location-simulator

# 终端 1: 启动 Python 后端
cd backend
python3 -m venv venv && source venv/bin/activate
pip install -r requirements.txt
python server.py
# → http://127.0.0.1:9898
# → WebSocket ws://127.0.0.1:9898/ws
# → API docs http://127.0.0.1:9898/docs

# 终端 2: 启动 React 前端
cd frontend
npm install
npm run dev
# → http://localhost:3000

# 终端 3: 启动 Electron (可选)
npm start
```

### 5.2 后端开发要点

#### 5.2.1 设备管理器 (`device_manager.py`)

```python
# 核心 API
from device_manager import device_manager

# 扫描设备
devices = await device_manager.scan_devices()

# 设置活动设备
await device_manager.set_active_device(udid)

# 模拟定位
result = await device_manager.simulate_location(31.2304, 121.4737)
# → {"success": True, "location": {"latitude": 31.2304, "longitude": 121.4737}}

# 停止模拟
await device_manager.stop_simulation()
```

**依赖**: `pymobiledevice3` 通过 usbmux 协议与 iOS 设备通信。设备必须开启开发者模式 (iOS 16+) 并通过 USB 连接。

#### 5.2.2 定位模拟引擎 (`location_sim.py`)

支持的模拟模式：

| 模式 | `SimulationMode` | 描述 |
|------|-----------------|------|
| 即时传送 | `TELEPORT` | 瞬间跳转到目标坐标 |
| 路线移动 | `ROUTE` | 沿预定义路线按速度移动 |
| 往返巡逻 | `PATROL` | 到达终点自动反向 |
| 圆形绕圈 | `CIRCLE` | 以某点为中心绕圈 |

```python
# 路线模拟
config = SimulationConfig(
    mode=SimulationMode.ROUTE,
    speed=5.0,              # m/s
    update_interval=1.0,    # 坐标更新间隔
    loop=False,             # 是否循环
    jitter=5.0,             # 随机抖动半径(米)
)

route = GPXRoute(
    name="上海外滩散步",
    waypoints=[
        Waypoint(31.2304, 121.4737),
        Waypoint(31.2400, 121.4800),
        Waypoint(31.2350, 121.4900),
    ]
)

await location_simulator.start_route(route, config)
```

#### 5.2.3 GPX 解析 (`gpx_parser.py`)

支持标准 GPX 1.1 格式：

```xml
<?xml version="1.0" encoding="UTF-8"?>
<gpx version="1.1" creator="LocationSim">
  <trk>
    <name>路线名称</name>
    <trkseg>
      <trkpt lat="31.2304" lon="121.4737">
        <ele>4.5</ele>
        <name>起点</name>
      </trkpt>
      <!-- 更多航点... -->
    </trkseg>
  </trk>
</gpx>
```

距离计算使用 Haversine 公式，精确到米级。航点插值算法每 5 米生成一个中间点确保平滑移动。

### 5.3 前端开发要点

#### 5.3.1 组件通信

```
App.jsx (状态中心)
  ├── 通过 props 下发数据
  │   ├── MapView       ← selectedPosition, waypoints, simState
  │   ├── SearchBar     ← onSelect callback
  │   ├── DevicePanel   ← devices, activeDevice, onSelect
  │   ├── RouteSimulator← simState, waypoints, onStartRoute...
  │   ├── Favorites     ← favorites, onSelect, onAdd, onDelete
  │   ├── GPXUploader   ← onRouteLoaded, waypoints
  │   └── StatusBar     ← wsConnected, serverStatus...
  │
  └── 通过 callbacks 接收事件
      ├── onMapClick    → setSelectedPosition, addWaypoint
      ├── onSelect      → handleTeleport
      └── onStartRoute  → handleStartRoute
```

#### 5.3.2 WebSocket 通信

```javascript
// useWebSocket hook — 自动重连
const { connected, subscribe, send } = useWebSocket()

// 订阅实时事件
useEffect(() => {
  const unsub = subscribe('simulation_state', (data) => {
    setSimState(data)  // {state, progress, current_location, ...}
  })
  return unsub
}, [subscribe])
```

#### 5.3.3 地图暗色主题

```css
/* Leaflet 暗色主题 */
.leaflet-tile {
  filter: brightness(0.6) invert(1) contrast(3)
          hue-rotate(200deg) saturate(0.3) brightness(0.7);
}
```

使用 CartoDB Dark Matter 瓦片 + CSS 滤镜实现全暗色效果。

### 5.4 Electron 集成

```javascript
// 主进程生命周期
app.whenReady()
  → startBackend()         // 启动 Python 后端
  → waitForBackend()       // 等待健康检查通过
  → createMainWindow()     // 创建窗口
  → createTray()           // 创建系统托盘

// 关闭行为
窗口关闭 → 隐藏到托盘 (不退出)
托盘退出 → stopBackend() → app.quit()
```

---

## 6. iOS App 开发

### 6.1 项目初始化

```bash
cd location-simulator-ios/App

# 安装 XcodeGen (如果还没装)
brew install xcodegen

# 生成 Xcode 项目
xcodegen generate

# 打开 Xcode
open LocationSim.xcodeproj
```

### 6.2 核心类设计

#### 6.2.1 LocationSimulator (ObservableObject)

```swift
@MainActor
final class LocationSimulator: NSObject, ObservableObject {
    static let shared = LocationSimulator()

    // 发布状态 (SwiftUI 自动更新)
    @Published var simulationState: SimulationState = .idle
    @Published var currentCoordinate: CLLocationCoordinate2D?
    @Published var currentRoute: SimulatedRoute?
    @Published var config: SimulationConfig = SimulationConfig()
    @Published var progress: Double = 0
    @Published var elapsedTime: TimeInterval = 0
    @Published var remainingDistance: CLLocationDistance = 0

    // 公共方法
    func teleport(to: CLLocationCoordinate2D)
    func startRoute(_ route: SimulatedRoute, config: SimulationConfig?)
    func pause()
    func resume()
    func stop()

    // 内部实现
    private func expandWaypoints(_ route: SimulatedRoute)  // 插值算法
    private func tick()                                     // 定时器回调
}
```

#### 6.2.2 数据模型

```swift
struct FavoriteLocation: Identifiable, Codable {
    var id: String = UUID().uuidString
    var name: String
    var latitude: Double
    var longitude: Double
    var icon: String = "📍"
    var createdAt: Date = Date()
}

struct SimulatedRoute: Identifiable, Codable {
    var id: String = UUID().uuidString
    var name: String
    var waypoints: [RouteWaypoint]
    var totalDistance: CLLocationDistance  // 计算属性

    struct RouteWaypoint: Identifiable, Codable {
        var latitude: Double
        var longitude: Double
        var name: String?
    }
}

enum SimulationState: String, Codable {
    case idle = "待机"
    case running = "运行中"
    case paused = "已暂停"
    case completed = "已完成"
}
```

### 6.3 iOS 签名与侧载

**开发签名 (7天有效期，免费 Apple ID)**：

```
Xcode → Signing & Capabilities
  Team: 你的 Apple ID
  Bundle Identifier: com.yourname.locationsim
  → Automatically manage signing: ON
```

**构建 IPA**：

```
Xcode → Product → Archive
  → Distribute App
  → Development (或 Ad Hoc)
  → Export .ipa
```

**侧载到设备**：

| 工具 | 平台 | 特点 |
|------|------|------|
| **AltStore** | Mac + iOS | 最流行，需电脑在同一个 WiFi |
| **SideStore** | iOS only | 无需电脑，首次配置后可无线侧载 |
| **Sideloadly** | Mac/Win | 拖入 IPA 即安装，适合一次性 |
| **TrollStore** | iOS 14-16.x | 无需签名，永久有效 (需特定漏洞) |

### 6.4 限制说明

> ⚠️ **非越狱 iOS App 无法修改系统 GPS**。侧载版本的 LocationSim 仅能在 App 自身的 MapKit 视图中显示模拟位置。其他 App（微信、地图等）不会受影响。
>
> 需要系统级效果请使用越狱插件，或通过 Mac 端使用开发者模式。

---

## 7. 越狱插件开发

### 7.1 编译环境

```bash
# 安装 Theos
bash -c "$(curl -fsSL https://raw.githubusercontent.com/theos/theos/master/bin/install-theos)"

# 验证安装
echo $THEOS  # → /opt/theos

# 安装附加工具
brew install ldid dpkg
```

### 7.2 纯 C 版 Hook (`Tweak.c`) — 推荐

无需 Theos/Logos 预处理，直接用 clang 编译：

```c
// 编译命令
clang \
    -arch arm64 -arch arm64e \
    -isysroot $(xcrun --sdk iphoneos --show-sdk-path) \
    -mios-version-min=14.0 \
    -dynamiclib \
    -o LocationFaker.dylib \
    Tweak.c \
    -framework CoreLocation -framework Foundation \
    -install_name /usr/lib/TweakInject/LocationFaker.dylib \
    -Wl,-dead_strip -O2

// 签名 (ldid)
ldid -S LocationFaker.dylib
```

**Hook 原理**：

```c
// 1. 获取 CLLocation 的 coordinate 方法的原始 IMP
Method method = class_getInstanceMethod(objc_getClass("CLLocation"),
                                         sel_registerName("coordinate"));
original_coordinate_imp = method_getImplementation(method);

// 2. 替换为我们的实现
IMP new_imp = imp_implementationWithBlock(^(id self) {
    // 从 UserDefaults 读取用户配置的坐标
    CLLocationCoordinate2D fake;
    fake.latitude = /* 从 com.locationsim.locationfaker 读取 */;
    fake.longitude = /* 从 com.locationsim.locationfaker 读取 */;
    return fake;
});
method_setImplementation(method, new_imp);
```

### 7.3 Logos 版 Hook (`Tweak.x`)

需要 Theos 预处理 (%hook 语法)：

```logos
%hook CLLocation
- (CLLocationCoordinate2D)coordinate {
    if (config.enabled) {
        return fakeCoordinate;  // 返回伪造坐标
    }
    return %orig;               // 返回真实坐标
}
%end

%hook CLLocationManager
// Hook 定位更新回调
%end
```

### 7.4 注入过滤 (`LocationFaker.plist`)

```xml
<key>Filter</key>
<dict>
    <key>Bundles</key>
    <array>
        <string>com.apple.locationd</string>     <!-- 定位守护进程 -->
        <string>com.apple.springboard</string>   <!-- 主屏幕 -->
    </array>
    <key>Executables</key>
    <array>
        <string>locationd</string>
    </array>
</dict>
```

**为什么主要注入 `locationd`？**

iOS 的定位服务架构中，`locationd` 是系统级定位守护进程。所有 App 通过 XPC 与 `locationd` 通信获取位置。在 `locationd` 层面替换坐标，所有 App 读取的都是伪造数据。

### 7.5 构建与安装

```bash
# 方式 1: 使用 install.sh (推荐)
./install.sh                        # 仅构建 .deb
./install.sh --install 192.168.1.x  # 构建 + SSH 安装

# 方式 2: 使用 Theos
cd tweak
make package FINALPACKAGE=1
# 产物在 tweak/packages/

# 方式 3: 手动步骤
# 步骤 1: 编译 dylib
clang -arch arm64 -arch arm64e \
    -isysroot $(xcrun --sdk iphoneos --show-sdk-path) \
    -mios-version-min=14.0 -dynamiclib \
    -o LocationFaker.dylib Tweak.c \
    -framework CoreLocation -framework Foundation

# 步骤 2: 创建 deb 目录结构
mkdir -p deb-root/{DEBIAN,var/jb/usr/lib/TweakInject,var/jb/Library/PreferenceLoader/Preferences}
cp LocationFaker.dylib deb-root/var/jb/usr/lib/TweakInject/
cp LocationFaker.plist deb-root/var/jb/usr/lib/TweakInject/
cp Resources/LocationFaker.plist deb-root/var/jb/Library/PreferenceLoader/Preferences/

# 步骤 3: 打包
cd deb-root/DEBIAN && tar czf /tmp/control.tar.gz ./*
cd .. && tar czf /tmp/data.tar.gz --exclude=DEBIAN ./*
cd /tmp && echo "2.0" > debian-binary
ar r LocationFaker.deb debian-binary control.tar.gz data.tar.gz

# 步骤 4: 安装到设备
scp LocationFaker.deb root@<IP>:/tmp/
ssh root@<IP> "dpkg -i /tmp/LocationFaker.deb && killall -9 SpringBoard"
```

### 7.6 Rootless 兼容性

现代越狱 (Dopamine, palera1n) 使用 rootless 架构。安装路径变化：

| 文件 | 旧路径 | Rootless 路径 |
|------|--------|---------------|
| dylib | `/usr/lib/TweakInject/` | `/var/jb/usr/lib/TweakInject/` |
| PreferenceLoader | `/Library/PreferenceLoader/` | `/var/jb/Library/PreferenceLoader/` |
| PreferenceBundles | `/Library/PreferenceBundles/` | `/var/jb/Library/PreferenceBundles/` |

本项目默认使用 rootless 路径 (`/var/jb/...`)，兼容所有现代越狱。

---

## 8. API 参考

### 8.1 REST API (macOS 后端)

Base URL: `http://127.0.0.1:9898/api`

#### 设备管理

| 方法 | 路径 | 描述 | 请求体 |
|------|------|------|--------|
| `GET` | `/devices` | 扫描所有已连接设备 | - |
| `POST` | `/devices/select` | 选择活动设备 | `{"udid": "..."}` |
| `GET` | `/devices/:udid` | 获取设备详情 | - |

**响应示例**：
```json
{
  "success": true,
  "devices": [
    {
      "udid": "00008110-xxxx",
      "name": "iPhone 15 Pro",
      "product_type": "iPhone16,1",
      "ios_version": "17.5",
      "status": "connected",
      "connection_type": "usb"
    }
  ],
  "active_udid": "00008110-xxxx"
}
```

#### 定位模拟

| 方法 | 路径 | 描述 | 请求体 |
|------|------|------|--------|
| `POST` | `/location/teleport` | 即时传送 | `{"latitude": 31.23, "longitude": 121.47}` |
| `POST` | `/location/route` | 开始路线模拟 | 见下方 RouteRequest |
| `POST` | `/location/pause` | 暂停 | - |
| `POST` | `/location/resume` | 恢复 | - |
| `POST` | `/location/stop` | 停止并恢复真实定位 | - |
| `PUT` | `/location/speed` | 动态调整速度 | `?speed=10.0` |
| `GET` | `/location/state` | 获取模拟状态 | - |

**RouteRequest 示例**：
```json
{
  "waypoints": [
    {"latitude": 31.2304, "longitude": 121.4737},
    {"latitude": 31.2400, "longitude": 121.4900}
  ],
  "name": "测试路线",
  "config": {
    "speed": 5.0,
    "loop": false,
    "reverse_on_complete": false,
    "update_interval": 1.0,
    "jitter": 5.0
  }
}
```

**状态响应**：
```json
{
  "mode": "route",
  "state": "running",
  "speed": 5.0,
  "loop": false,
  "route_name": "测试路线",
  "progress": 45.2,
  "elapsed_time": 120.5,
  "remaining_distance": 350.0,
  "current_location": {
    "latitude": 31.2350,
    "longitude": 121.4820
  },
  "total_waypoints": 15
}
```

#### 收藏夹

| 方法 | 路径 | 描述 |
|------|------|------|
| `GET` | `/favorites` | 获取所有收藏 |
| `POST` | `/favorites` | 添加收藏 `{"name":"...", "latitude":..., "longitude":...}` |
| `DELETE` | `/favorites/:id` | 删除收藏 |

#### GPX

| 方法 | 路径 | 描述 |
|------|------|------|
| `POST` | `/gpx/import` | 上传 .gpx 文件 (multipart/form-data) |
| `POST` | `/gpx/export` | 导出路线为 .gpx (返回文件下载) |

### 8.2 WebSocket 事件

连接地址: `ws://127.0.0.1:9898/ws`

**推送事件类型**：

| 事件类型 | 触发时机 | 数据结构 |
|---------|---------|---------|
| `connection` | 客户端连接 | `{"message": "已连接"}` |
| `simulation_state` | 模拟状态变更 | `SimulationStateData` |
| `location_changed` | 定位更新 | `{"success": true, "location": {...}}` |
| `device_selected` | 切换设备 | `iOSDevice` |
| `favorites_updated` | 收藏夹变更 | `[...favorites]` |
| `pong` | 响应 ping | - |

**客户端命令**：
```json
{"command": "ping"}
```

### 8.3 iOS App 内部 API

由于 iOS 端是纯本地 App，所有逻辑在 `LocationSimulator` 单例中：

```swift
// 传送
LocationSimulator.shared.teleport(to: coord)

// 路线模拟
let route = SimulatedRoute(name: "路线", waypoints: [...])
LocationSimulator.shared.startRoute(route, config: ...)

// 控制
LocationSimulator.shared.pause()
LocationSimulator.shared.resume()
LocationSimulator.shared.stop()

// 状态 (Combine @Published)
simulator.$simulationState  // Publisher<SimulationState>
simulator.$progress         // Publisher<Double>
simulator.$currentCoordinate // Publisher<CLLocationCoordinate2D?>
```

---

## 9. 构建与打包

### 9.1 macOS 应用打包

```bash
cd location-simulator

# 1. 构建前端
cd frontend && npm run build && cd ..

# 2. 打包 Electron 应用
npm run build

# 产物说明:
# release/LocationSim-1.0.0.dmg       # macOS 安装包
# release/LocationSim-1.0.0-mac.zip   # macOS 便携版
# release/LocationSim-1.0.0.exe       # Windows 安装包 (有限功能)
```

**macOS 签名 (可选)**：
```bash
export CSC_LINK="~/DeveloperIDApplication.p12"
export CSC_KEY_PASSWORD="..."
npm run build
```

### 9.2 iOS App (IPA) 打包

```bash
cd location-simulator-ios/App

# 1. 生成 Xcode 项目
xcodegen generate

# 2. 构建 Archive
xcodebuild \
    -project LocationSim.xcodeproj \
    -scheme LocationSim \
    -configuration Release \
    -archivePath build/LocationSim.xcarchive \
    archive

# 3. 导出 IPA
xcodebuild \
    -exportArchive \
    -archivePath build/LocationSim.xcarchive \
    -exportOptionsPlist ../scripts/exportOptions.plist \
    -exportPath build/

# 产物: build/LocationSim.ipa
```

### 9.3 越狱插件 (deb) 打包

```bash
cd location-simulator-ios

# 一键构建 (Mac 上)
./install.sh

# 产物: build/LocationFaker_1.0.0_iphoneos-arm.deb
```

### 9.4 验证产物

```bash
# 验证 .deb 包
ar t LocationFaker_1.0.0_iphoneos-arm.deb
# 输出: debian-binary, control.tar.gz, data.tar.gz

# 查看包信息
tar xzf control.tar.gz -O ./control

# 查看安装文件
tar tzf data.tar.gz

# 验证 .ipa 包
unzip -l LocationSim.ipa
# 应包含: Payload/LocationSim.app/...
```

---

## 10. 部署指南

### 10.1 iOS 开发者模式设置

```
iOS 设备操作:
  设置 → 隐私与安全性 → 开发者模式 → 开启
  → 设备重启
  → 解锁后确认开启开发者模式
  → USB 连接 Mac，点击"信任此电脑"
```

### 10.2 macOS 桌面端部署

```bash
# 安装
brew install python@3.12 node
git clone <repo> && cd location-simulator
npm run install:all

# 启动
npm run dev          # 开发模式 (前后端热重载)
npm run dev:backend  # 仅后端
npm run dev:frontend # 仅前端

# 生产模式
npm run build        # 打包为 .dmg
open release/*.dmg   # 安装
```

### 10.3 iOS App 侧载部署

```
1. Mac 上构建 IPA (见 9.2)
2. 在 iPhone 上安装 AltStore:
   - Mac 安装 AltServer (altstore.io)
   - USB 连接 iPhone
   - AltServer → Install AltStore → 选择你的设备
3. 在 iPhone 的 AltStore 中:
   - My Apps → + → 选择 LocationSim.ipa
   - 首次需要输入 Apple ID 密码 (用于签名)
4. 每 7 天在 AltStore 中点击 Refresh All 续签
```

### 10.4 越狱插件部署

```bash
# 前置: iOS 设备已越狱 (Dopamine / palera1n / unc0ver 等)

# 方式 A: SSH 安装
scp LocationFaker_*.deb root@<设备IP>:/tmp/
ssh root@<设备IP>
dpkg -i /tmp/LocationFaker_*.deb
killall -9 SpringBoard

# 方式 B: Filza 安装
# 1. AirDrop/微信 把 .deb 传到手机
# 2. Filza 打开 → 点击 .deb → 安装
# 3. Respring

# 方式 C: Sileo/Zebra 安装
# 1. 把 .deb 放到 /var/mobile/Documents/
# 2. Sileo → 文件 → 选择 .deb → 安装

# 安装后配置:
# 设置 → LocationFaker → 开启 → 输入坐标 → 应用
```

---

## 11. 常见问题

### 11.1 开发环境

| 问题 | 解决方案 |
|------|---------|
| `pymobiledevice3` 安装失败 | `brew install libusb` 然后重试 `pip install pymobiledevice3` |
| Vite 代理 502 错误 | 确认后端已启动: `curl http://127.0.0.1:9898/api/health` |
| Electron 启动白屏 | 检查前端是否已构建: `cd frontend && npm run build` |
| XcodeGen 报错 | `brew upgrade xcodegen` 升级到最新版 |

### 11.2 设备连接

| 问题 | 解决方案 |
|------|---------|
| 设备列表为空 | 1) 确认 USB 线支持数据传蝭 2) 设备解锁并"信任" 3) `killall -9 usbmuxd` |
| "Developer Mode disabled" | iOS 设置 → 隐私与安全性 → 开发者模式 → 开启并重启 |
| "Developer Image not mounted" | 用 Xcode 连接一次设备，自动安装 DeveloperDiskImage |
| 定位模拟不生效 | 模拟后等待 5-10 秒，某些 App 需要杀掉重启 |

### 11.3 构建打包

| 问题 | 解决方案 |
|------|---------|
| `clang: error: no such sysroot` | `sudo xcode-select --reset` |
| `ar: command not found` | Windows: 安装 MinGW; Mac: `brew install binutils` |
| IPA 无法安装 | 检查 UDID 是否在 Provisioning Profile 中 |
| deb 安装后无效果 | 检查 `LocationFaker.plist` Filter 配置，确认注入目标进程 |

### 11.4 iOS 定位机制

| 问题 | 说明 |
|------|------|
| 为什么非越狱 App 不能修改系统 GPS? | iOS 沙盒隔离，每个 App 有独立的定位权限和数据通道 |
| `locationd` 是什么? | 系统定位守护进程，所有 App 通过它获取 GPS 数据 |
| 模拟定位会持续多久? | 开发者模式: 直到手动停止或断开 USB；越狱: 直到关闭开关 |
| 模拟定位耗电吗? | 几乎不额外耗电，因为只是替换数据源而非持续使用 GPS |

---

## 12. 贡献规范

### 12.1 代码风格

- **Python**: 遵循 PEP 8，使用 `black` 格式化
- **JavaScript/React**: 使用 Prettier + ESLint
- **Swift**: 遵循 Apple Swift Style Guide
- **Objective-C/Logos**: 遵循 Cocoa 命名规范

### 12.2 提交规范

```
feat: 添加路线循环模式
fix: 修复 GPX 解析器命名空间处理
docs: 更新 API 文档
refactor: 重构设备管理器
test: 添加定位模拟引擎单元测试
chore: 更新依赖版本
```

### 12.3 分支策略

```
main         ← 稳定发布版本
├── develop  ← 开发主分支
│   ├── feat/xxx
│   ├── fix/xxx
│   └── refactor/xxx
└── release/x.x.x
```

### 12.4 测试

```bash
# Python 后端测试
cd backend && python -m pytest

# 前端测试
cd frontend && npm test

# iOS App 测试
# Xcode → Product → Test (⌘U)

# 手动验证清单
□ 设备扫描正常
□ 即时传送生效
□ 路线模拟开始/暂停/继续/停止
□ 速度调整实时生效
□ GPX 导入/导出正确
□ 收藏夹 CRUD 正常
□ WebSocket 推送正常
□ 系统托盘功能正常
```

---

## 附录

### A. 速度参考表

| 模式 | m/s | km/h | 适用场景 |
|------|-----|------|---------|
| 🚶 步行 | 1.4 | 5 | 步行导航测试 |
| 🏃 慢跑 | 2.8 | 10 | 运动 App |
| 🏃 快跑 | 4.0 | 14.4 | 跑步测试 |
| 🚲 骑行 | 6.0 | 21.6 | 骑行导航 |
| 🚗 城市开车 | 12.0 | 43.2 | 市区导航 |
| 🚗 高速开车 | 30.0 | 108 | 高速导航 |
| 🚄 高铁 | 80.0 | 288 | 跨城快速移动 |

### B. 常用坐标参考

| 地点 | 纬度 | 经度 |
|------|------|------|
| 北京天安门 | 39.9087 | 116.3975 |
| 上海外滩 | 31.2304 | 121.4737 |
| 深圳腾讯大厦 | 22.5405 | 113.9345 |
| 杭州西湖 | 30.2460 | 120.1536 |
| 成都春熙路 | 30.6574 | 104.0815 |

### C. GPX 文件示例

```xml
<?xml version="1.0" encoding="UTF-8"?>
<gpx version="1.1" creator="LocationSim"
     xmlns="http://www.topografix.com/GPX/1/1">
  <trk>
    <name>上海外滩 → 陆家嘴</name>
    <trkseg>
      <trkpt lat="31.2304" lon="121.4737">
        <name>外滩起点</name>
      </trkpt>
      <trkpt lat="31.2350" lon="121.4850">
        <name>南京东路</name>
      </trkpt>
      <trkpt lat="31.2400" lon="121.5000">
        <name>陆家嘴</name>
      </trkpt>
    </trkseg>
  </trk>
</gpx>
```

### D. 项目链接

| 资源 | 链接 |
|------|------|
| pymobiledevice3 | https://github.com/doronz88/pymobiledevice3 |
| Theos | https://theos.dev/ |
| AltStore | https://altstore.io/ |
| SideStore | https://sidestore.io/ |
| XcodeGen | https://github.com/yonaskolb/XcodeGen |
| Leaflet | https://leafletjs.com/ |
| FastAPI | https://fastapi.tiangolo.com/ |

---

<p align="center">
  <strong>LocationSim</strong> — 让定位模拟触手可及<br>
  <sub>© 2024 LocationSim Project · MIT License</sub>
</p>
