# 📍 LocationSim — iOS 定位模拟器

> 基于 iOS 开发者模式的系统级定位修改工具，无需越狱，所有 App 均可见模拟定位。

![License](https://img.shields.io/badge/license-MIT-blue)
![Platform](https://img.shields.io/badge/platform-macOS-lightgrey)
![iOS](https://img.shields.io/badge/iOS-%3E%3D16.0-brightgreen)

---

## 🎯 功能特性

| 功能 | 描述 |
|------|------|
| 📍 **即时传送** | 点击地图任意位置，设备定位立即跳转 |
| 🗺️ **路线模拟** | 在地图上绘制路线，模拟沿路移动（步行/跑步/开车/高铁速度） |
| 🔄 **循环巡逻** | 路线到达终点后自动循环或反向折返 |
| 📂 **GPX 导入/导出** | 支持标准 GPX 1.1 格式，可导入外部路线或导出分享 |
| ⭐ **收藏夹** | 保存常用位置，一键传送 |
| 🔍 **地点搜索** | 基于 OpenStreetMap 的地理编码，支持中文搜索 |
| 🎛️ **速度控制** | 滑块精确控制移动速度 (0.5~80 m/s)，预设步行/跑步/开车/高铁 |
| 📊 **实时状态** | WebSocket 实时推送模拟进度、剩余距离、已用时间 |
| 🌓 **暗色主题** | iOS 风格暗色界面，地图自动适配暗色主题 |

## 🔧 工作原理

```
┌──────────────────┐     USB/WiFi      ┌─────────────────┐
│   macOS 电脑      │ ◄──────────────► │   iOS 设备        │
│                   │                   │                   │
│  ┌─────────────┐  │  Developer Mode   │  ┌─────────────┐  │
│  │ LocationSim │──┼──────────────────┼─►│ iOS 系统     │  │
│  │ (Electron)  │  │  DVTService       │  │ 定位服务     │  │
│  └─────────────┘  │  set_location()   │  └─────────────┘  │
│        │          │                   │        │          │
│        ▼          │                   │        ▼          │
│  ┌─────────────┐  │                   │  ┌─────────────┐  │
│  │ Python 后端  │──┼───────────────────┼─►│ 所有 App    │  │
│  │ pymobiledev │  │                   │  │ (地图/微信/  │  │
│  │ ice3        │  │                   │  │ 外卖/打车…) │  │
│  └─────────────┘  │                   │  └─────────────┘  │
└──────────────────┘                   └─────────────────┘
```

**核心技术栈：**
- **[pymobiledevice3](https://github.com/doronz88/pymobiledevice3)** — Python 库，通过 USB/网络与 iOS 设备通信
- **com.apple.dt.simulatelocation** — Apple 开发者工具服务，系统级定位模拟
- **Developer Disk Image** — iOS 开发者模式必需组件

**为什么是系统级？**
iOS 的 `DVTService` 是在系统层面修改 GPS 数据源，所有应用（地图、微信、外卖、打车等）读取的都是模拟后的坐标，而非单个 App 的 Hook。

## 📋 环境要求

### macOS 电脑端
- **macOS 12 Monterey** 或更高版本
- **Python 3.9+** 
- **Node.js 18+** （用于前端和 Electron）
- **Xcode Command Line Tools**（提供开发者工具链）
- iTunes / Apple Mobile Device 驱动

### iOS 设备端
- **iOS 16.0** 或更高版本（iOS 16+ 才有公开的开发者模式开关）
- **开启开发者模式**：设置 → 隐私与安全性 → 开发者模式
- **通过 USB 连接到 Mac**（WiFi 连接也可，但 USB 更稳定）
- **信任此电脑**：连接后设备上点击「信任」

> ⚠️ **重要**：iOS 17+ 设备首次使用需要先安装 Developer Disk Image。连接 Xcode 一次即可自动安装。

## 🚀 快速开始

### 1. 克隆项目

```bash
git clone https://github.com/yourusername/locationsim.git
cd locationsim
```

### 2. 安装依赖

```bash
# 一键安装所有依赖
npm run install:all

# 或分别安装：
# 前端依赖
cd frontend && npm install && cd ..

# Python 后端依赖
cd backend && pip install -r requirements.txt && cd ..

# Electron 依赖（可选，开发时使用）
npm install
```

### 3. 连接 iOS 设备

1. 用 USB 数据线将 iPhone/iPad 连接到 Mac
2. 在 iOS 设备上：**设置 → 隐私与安全性 → 开发者模式** → 开启
3. 设备重启后，解锁并信任此电脑
4. 验证连接：
   ```bash
   cd backend
   python -c "from pymobiledevice3.usbmux import list_devices; print(list_devices())"
   ```

### 4. 启动应用

```bash
# 开发模式（前后端热重载）
npm run dev

# 或分别启动：
npm run dev:backend   # Python 后端 → http://127.0.0.1:9898
npm run dev:frontend  # React 前端 → http://localhost:3000
```

打开浏览器访问 `http://localhost:3000` 即可使用。

### 5. 打包为 macOS 应用（可选）

```bash
npm run build
# 打包产物在 release/ 目录
```

## 📖 使用指南

### 即时传送定位
1. 在左侧「设备管理」中选择目标设备
2. 在地图上直接点击目标位置，或在搜索框中搜索地址
3. 定位立即生效，设备上所有 App 都会使用新位置

### 路线模拟
1. 在地图上依次点击，添加多个导航点（起点 + 途经点 + 终点）
2. 在「路线模拟」面板中选择移动速度
3. 点击「开始路线模拟」
4. 可随时暂停/继续/停止
5. 进度条显示当前位置和剩余距离

### 导入 GPX 路线
1. 准备 `.gpx` 格式的路线文件
2. 点击「导入 GPX」按钮选择文件
3. 路线自动加载到地图，可立即开始模拟

### 收藏地点
1. 在地图上点击目标位置
2. 在收藏夹面板点击「添加」
3. 输入名称后保存
4. 下次点击收藏项即可一键传送

### 速度参考
| 模式 | 速度 | 适用场景 |
|------|------|----------|
| 🚶 步行 | 1.4 m/s (5 km/h) | 模拟步行导航测试 |
| 🏃 跑步 | 4.0 m/s (14 km/h) | 运动 App 模拟 |
| 🚗 开车 | 12 m/s (43 km/h) | 导航/打车 App 测试 |
| 🚄 高铁 | 80 m/s (288 km/h) | 快速跨城移动 |

## 🗂️ 项目结构

```
location-simulator/
├── backend/                    # Python 后端服务
│   ├── server.py               # FastAPI 主服务 (REST + WebSocket)
│   ├── device_manager.py       # iOS 设备发现与管理
│   ├── location_sim.py         # 定位模拟引擎 (传送/路线/循环)
│   ├── gpx_parser.py           # GPX 解析与生成
│   ├── requirements.txt        # Python 依赖
│   └── favorites.json          # 收藏夹数据 (自动生成)
├── frontend/                   # React 前端界面
│   ├── src/
│   │   ├── App.jsx             # 主应用组件
│   │   ├── main.jsx            # 入口文件
│   │   ├── components/
│   │   │   ├── MapView.jsx     # 地图交互组件 (Leaflet)
│   │   │   ├── SearchBar.jsx   # 地点搜索
│   │   │   ├── DevicePanel.jsx # 设备管理面板
│   │   │   ├── RouteSimulator.jsx # 路线模拟控制
│   │   │   ├── Favorites.jsx   # 收藏夹
│   │   │   ├── GPXUploader.jsx # GPX 导入导出
│   │   │   └── StatusBar.jsx   # 底部状态栏
│   │   ├── hooks/
│   │   │   └── useWebSocket.js # WebSocket 连接管理
│   │   ├── utils/
│   │   │   ├── api.js          # REST API 客户端
│   │   │   └── debounce.js     # 防抖工具函数
│   │   └── styles/
│   │       └── global.css      # 全局样式 (iOS 暗色主题)
│   ├── index.html
│   ├── vite.config.js
│   └── package.json
├── electron/                   # Electron 桌面壳
│   ├── main.js                 # 主进程 (窗口/托盘/生命周期)
│   ├── preload.js              # 安全的 IPC 桥接
│   └── entitlements.mac.plist  # macOS 安全授权
├── package.json                # 根项目配置 (构建/打包)
└── README.md
```

## 🔌 API 接口

### REST API

| 方法 | 路径 | 描述 |
|------|------|------|
| `GET` | `/api/devices` | 获取所有已连接设备 |
| `POST` | `/api/devices/select` | 选择活动设备 |
| `POST` | `/api/location/teleport` | 即时传送定位 |
| `POST` | `/api/location/route` | 开始路线模拟 |
| `POST` | `/api/location/pause` | 暂停模拟 |
| `POST` | `/api/location/resume` | 恢复模拟 |
| `POST` | `/api/location/stop` | 停止模拟 |
| `PUT` | `/api/location/speed` | 调整速度 |
| `GET` | `/api/location/state` | 获取模拟状态 |
| `GET` | `/api/favorites` | 获取收藏夹 |
| `POST` | `/api/favorites` | 添加收藏 |
| `DELETE` | `/api/favorites/:id` | 删除收藏 |
| `POST` | `/api/gpx/import` | 导入 GPX 文件 |
| `GET` | `/api/health` | 健康检查 |

### WebSocket (`/ws`)

实时推送以下事件：
- `simulation_state` — 模拟状态变更（进度/位置/剩余距离）
- `location_changed` — 定位更新
- `device_selected` — 设备切换
- `favorites_updated` — 收藏夹变更

## ⚠️ 常见问题

### Q: 设备未检测到？
A: 
1. 确认 USB 数据线支持数据传输（非仅充电线）
2. iOS 设备解锁后点击「信任此电脑」
3. 运行 `pip install pymobiledevice3` 确保库已安装
4. macOS 系统偏好设置中确认没有安全拦截

### Q: 提示 "Developer Mode not enabled"？
A: iOS 16+ 需手动开启：**设置 → 隐私与安全性 → 开发者模式**，开启后设备会重启。

### Q: 模拟定位后某些 App 仍然显示真实位置？
A: 
1. 确认设备开发者模式已开启
2. 尝试在模拟定位后重启目标 App
3. iOS 系统定位缓存可能需要 1-2 分钟刷新

### Q: 如何停止模拟恢复真实定位？
A: 在应用中点击「停止」按钮，或断开设备 USB 连接约 5 分钟后自动恢复。

### Q: 支持 Windows/Linux 吗？
A: 前端界面支持所有平台，但 **iOS 设备通信依赖 macOS + Xcode 工具链**。Windows/Linux 可作为查看地图的只读客户端。

## 🛡️ 免责声明

本工具仅供**合法用途**使用，包括但不限于：
- 应用开发者测试定位相关功能
- 隐私保护研究
- 自动化测试

**禁止用于：**
- 欺骗外卖/网约车平台
- 游戏作弊（如 Pokémon GO）
- 任何违反服务条款的行为

使用者需自行承担所有责任。开发者不对任何滥用行为负责。

## 📄 License

MIT License © 2024 LocationSim

---

<p align="center">
  <sub>Built with ❤️ using Python, React, Leaflet & Electron</sub>
</p>
