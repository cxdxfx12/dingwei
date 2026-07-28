# 📍 LocationSim iOS — 手机端定位模拟方案

> 可直接安装到 iPhone 的定位修改方案，包含 SwiftUI App（侧载）和越狱插件（系统级）。

---

## 🎯 两种方案

| | **iOS App (侧载)** | **越狱插件 (deb)** |
|---|---|---|
| **安装方式** | AltStore / SideStore / Sideloadly | Cydia / Sileo / Zebra |
| **需要越狱** | ❌ 不需要 | ✅ 需要 |
| **需要电脑** | 首次安装需要 | 不需要 |
| **有效期** | 7天（免费账号）| 永久 |
| **作用范围** | App 自身内部 | 🔥 **系统级，所有 App** |
| **效果** | 本 App 地图里看模拟定位 | 微信/地图/外卖/打车都显示模拟定位 |

---

## 📱 方案一：iOS App（侧载安装，无需越狱）

### 安装步骤

#### 1. 准备 Xcode 项目（在 Mac 上）

```bash
# 1. 打开 Xcode
# 2. File → New → Project → iOS → App
#    Product Name: LocationSim
#    Interface: SwiftUI
#    Language: Swift

# 3. 将以下目录的所有 .swift 文件拖入 Xcode:
#    App/Sources/LocationSimCore/
```

#### 2. 配置签名

```
Xcode → 项目 → Signing & Capabilities:
  - Team: 选择你的 Apple ID
  - Bundle Identifier: com.yourname.locationsim
```

#### 3. 侧载到手机

**方式 A：AltStore（推荐）**
```
1. 在 Mac 上安装 AltServer (altstore.io)
2. 用数据线连接 iPhone
3. AltServer 菜单 → Install AltStore → 选择你的 iPhone
4. 在 iPhone 上打开 AltStore
5. My Apps → + → 选择 LocationSim.ipa
```

**方式 B：Sideloadly**
```
1. 下载 Sideloadly (sideloadly.io)
2. 用数据线连接 iPhone
3. 拖入 IPA 文件
4. 输入 Apple ID（用于签名）
5. 点击 Start
```

**方式 C：SideStore（无线安装，推荐进阶用户）**
```
1. 安装 SideStore (sidestore.io)
2. 首次配置后，后续可通过 WiFi 无线侧载
3. 无需电脑在身边
```

### App 功能

| 功能 | 描述 |
|------|------|
| 🗺️ 地图选点 | MapKit 原生地图，点击即可选择目标位置 |
| 📍 即时传送 | 一键切换到任意坐标 |
| 🔍 地点搜索 | 搜索地址自动定位 |
| 🛣️ 路线模拟 | 多点路线，支持步行/跑步/开车/高铁速度 |
| ⭐ 收藏夹 | 保存常用位置，快速切换 |
| 📂 GPX 导入 | 支持标准 .gpx 路线文件导入 |
| 🎛️ 速度控制 | 0.5~80 m/s 精确速度控制 |

> ⚠️ **注意**：侧载版本仅能在本 App 内模拟定位。要影响其他 App（微信、地图等），需要下面的越狱插件。

---

## 🔓 方案二：越狱插件（系统级定位伪造）

这才是真正的"自由更改定位"——安装后影响手机上**所有 App** 读取的 GPS 坐标。

### 安装步骤

#### 1. 构建 deb 包

```bash
# 在 Mac 上（需要 Theos）
cd tweak
make package FINALPACKAGE=1

# 产物在 tweak/packages/ 目录下
# 如: com.locationsim.locationfaker_1.0.0_iphoneos-arm.deb
```

#### 2. 安装到越狱设备

```bash
# 通过 SSH
scp packages/*.deb root@<iPhone_IP>:/tmp/
ssh root@<iPhone_IP>
dpkg -i /tmp/*.deb
killall -9 SpringBoard

# 或通过 Filza（在 iPhone 上）
# 1. 用 AirDrop/微信 把 .deb 传到手机
# 2. 在 Filza 中打开 .deb 文件
# 3. 点击右上角 "安装"
# 4. Respring
```

#### 3. 配置伪造坐标

安装后在 **设置 App** 中找到 `LocationFaker` 面板：

```
设置 → LocationFaker
  ├── 启用定位伪造  [开关]
  ├── 伪造模式      [固定 | 路线 | 随机]
  ├── 纬度          31.230400
  ├── 经度          121.473700
  └── 应用          [按钮：应用设置]
```

配置实时生效，所有 App 下次请求定位时读取伪造坐标。

### 工作原理

```
┌──────────────────────────────┐
│  iOS 系统定位服务             │
│                              │
│  locationd (定位守护进程)     │
│      │                       │
│      ▼                       │
│  ┌──────────────────────┐    │
│  │  LocationFaker Hook  │◄── 注入到定位服务
│  │                      │    │
│  │  CLLocationManager   │    │
│  │  → didUpdateLocations│── 拦截定位回调
│  │                      │    │
│  │  CLLocation          │    │
│  │  → coordinate        │── 替换坐标属性
│  │  → altitude          │    │
│  │  → speed/course      │    │
│  └──────┬───────────────┘    │
│         │                    │
│         ▼                    │
│  ┌──────────────────────┐    │
│  │  所有 App (微信/地图  │    │
│  │  外卖/打车/游戏…)    │◄── 读取到的都是
│  │                      │    伪造坐标
│  └──────────────────────┘    │
└──────────────────────────────┘
```

---

## 📂 项目结构

```
location-simulator-ios/
├── App/                                    # iOS App (SwiftUI)
│   ├── Package.swift                       # Swift Package 定义
│   └── Sources/LocationSimCore/
│       ├── LocationSimApp.swift            # @main 入口
│       ├── Info.plist                      # App 配置
│       ├── Models/
│       │   └── LocationModels.swift        # 数据模型
│       ├── Services/
│       │   ├── LocationSimulator.swift     # 定位模拟引擎
│       │   ├── StorageManager.swift        # 本地存储
│       │   └── GPXParser.swift             # GPX 解析器
│       └── Views/
│           ├── ContentView.swift           # 主Tab导航
│           ├── MapScreen.swift             # 地图界面
│           ├── FavoritesScreen.swift        # 收藏夹
│           ├── RoutesScreen.swift           # 路线管理
│           └── SettingsScreen.swift         # 设置
├── tweak/                                  # 越狱插件 (Theos)
│   ├── Makefile                            # Theos 构建配置
│   ├── control                             # deb 元数据
│   ├── Tweak.x                             # CoreLocation Hook (核心)
│   ├── LocationFaker.plist                 # 注入过滤
│   ├── Preferences.m                       # 设置面板
│   └── Resources/
│       └── LocationFaker.plist             # 设置面板布局
├── scripts/
│   ├── build_ios_app.sh                    # iOS App 构建指南
│   └── build_tweak.sh                      # 越狱插件构建脚本
└── README.md
```

---

## ⚡ 快速对比：三种定位修改方式

| | LocationSim Desktop (macOS) | iOS App (侧载) | 越狱插件 |
|---|---|---|---|
| 需要 Mac | ✅ 是 | 仅首次安装 | ❌ |
| 需要越狱 | ❌ | ❌ | ✅ |
| 系统级效果 | ✅ | ❌ | ✅ |
| 所有App可见 | ✅ | ❌ | ✅ |
| 安装复杂度 | 中等 | 简单 | 中等 |

---

## ⚠️ 免责声明

本工具仅供**合法用途**：
- 应用开发者测试定位相关功能
- 隐私保护研究
- 自动化测试

**禁止用于：**
- 欺骗外卖/网约车平台
- 游戏作弊（如 Pokémon GO 等）
- 任何违反服务条款的行为

使用者自行承担所有责任。

---

## 🔗 相关资源

- [Theos 安装指南](https://theos.dev/)
- [AltStore 官网](https://altstore.io/)
- [SideStore 官网](https://sidestore.io/)
- [Sideloadly 官网](https://sideloadly.io/)
- [pymobiledevice3 (Mac端控制)](https://github.com/doronz88/pymobiledevice3)
