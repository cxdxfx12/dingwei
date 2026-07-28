#!/bin/bash
# ============================================================
# LocationSim iOS App 构建 & 打包脚本
# 生成可侧载的 IPA 文件
#
# 使用方法:
#   1. 在 Xcode 中打开项目 (open App/LocationSim.xcodeproj)
#   2. 选择签名证书和 Provisioning Profile
#   3. Product -> Archive
#
#   或者用命令行:
#   ./scripts/build_ios_app.sh
#
# 侧载工具:
#   - AltStore (altstore.io) - 推荐，7天签名
#   - SideStore (sidestore.io) - 无需电脑
#   - Sideloadly (sideloadly.io)
#   - TrollStore (仅限iOS 14-15.x, 无需签名)
# ============================================================

set -e

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"
APP_DIR="$PROJECT_DIR/App"

echo "📱 LocationSim iOS App Builder"
echo "============================================"
echo ""

# 检查环境
if ! command -v xcodebuild &> /dev/null; then
    echo "⚠️  xcodebuild not found."
    echo "   Make sure Xcode and Command Line Tools are installed."
    echo ""
    echo "📋 Manual Build Instructions (在 Mac 上):"
    echo ""
    echo "1. 创建 Xcode 项目:"
    echo "   打开 Xcode → File → New → Project → iOS → App"
    echo "   Product Name: LocationSim"
    echo "   Interface: SwiftUI"
    echo "   Language: Swift"
    echo ""
    echo "2. 添加源文件:"
    echo "   将 App/Sources/LocationSimCore/ 下的所有文件"
    echo "   拖入 Xcode 项目导航器"
    echo ""
    echo "3. 配置签名:"
    echo "   Signing & Capabilities → Team → 选择你的 Apple ID"
    echo ""
    echo "4. 构建 IPA:"
    echo "   Product → Archive → Distribute App → Development"
    echo ""
    echo "5. 侧载到设备:"
    echo "   - AltStore: 在 iPhone 上安装 AltStore, 用数据线连接"
    echo "   - Sideloadly: 拖入 IPA 文件即可安装"
    echo "   - SideStore: 通过 WiFi 无线侧载"
    echo ""
    echo "============================================"
    echo ""
    echo "📁 源文件目录结构:"
    find "$APP_DIR/Sources" -name "*.swift" | sort | while read f; do
        echo "   $(echo $f | sed "s|$APP_DIR/||")"
    done
    echo ""
    echo "📦 项目包含 $(( $(find "$APP_DIR/Sources" -name "*.swift" | wc -l) )) 个 Swift 源文件"
    exit 0
fi

# 如果 Xcode 可用，尝试构建
echo "🔨 Building with xcodebuild..."

WORKSPACE="$APP_DIR/LocationSim.xcworkspace"
PROJECT="$APP_DIR/LocationSim.xcodeproj"
SCHEME="LocationSim"
CONFIGURATION="Release"
DERIVED_DATA="$APP_DIR/.build"
OUTPUT_DIR="$PROJECT_DIR/build"

mkdir -p "$OUTPUT_DIR"

# 构建
xcodebuild \
    -project "$PROJECT" \
    -scheme "$SCHEME" \
    -configuration "$CONFIGURATION" \
    -derivedDataPath "$DERIVED_DATA" \
    -destination 'generic/platform=iOS' \
    clean archive \
    -archivePath "$OUTPUT_DIR/LocationSim.xcarchive"

# 导出 IPA
xcodebuild \
    -exportArchive \
    -archivePath "$OUTPUT_DIR/LocationSim.xcarchive" \
    -exportOptionsPlist "$SCRIPT_DIR/exportOptions.plist" \
    -exportPath "$OUTPUT_DIR"

echo ""
echo "✅ IPA 已生成: $OUTPUT_DIR/LocationSim.ipa"
echo ""
echo "📱 安装方式:"
echo "   1. AltStore: 连接 iPhone, 在 AltStore 中安装"
echo "   2. Sideloadly: 拖入 IPA 到 Sideloadly"
echo "   3. 越狱设备: Filza 直接安装"
