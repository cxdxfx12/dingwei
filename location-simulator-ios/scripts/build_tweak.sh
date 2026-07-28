#!/bin/bash
# ============================================================
# LocationFaker 越狱插件构建脚本
# 使用方法: ./scripts/build_tweak.sh
#
# 前置条件:
#   1. macOS 系统
#   2. 安装 Theos: https://theos.dev/
#   3. iOS 设备已越狱
# ============================================================

set -e

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"
TWEAK_DIR="$PROJECT_DIR/tweak"

echo "🔨 Building LocationFaker tweak..."
echo "   Project: $TWEAK_DIR"

# 检查 Theos 是否已安装
if [ -z "$THEOS" ]; then
    if [ -d "/opt/theos" ]; then
        export THEOS=/opt/theos
    elif [ -d "$HOME/theos" ]; then
        export THEOS=$HOME/theos
    else
        echo "❌ Theos not found!"
        echo "   Install: git clone https://github.com/theos/theos.git /opt/theos"
        exit 1
    fi
fi

echo "   THEOS: $THEOS"

# 编译
cd "$TWEAK_DIR"
make clean 2>/dev/null || true
make package FINALPACKAGE=1

# 打包结果
echo ""
echo "✅ Build complete!"
echo "   Package: $TWEAK_DIR/packages/"
ls -la "$TWEAK_DIR/packages/" 2>/dev/null || echo "   (check packages/ directory)"

echo ""
echo "📱 To install on device:"
echo "   1. Copy .deb to device:  scp packages/*.deb root@<device_ip>:/tmp/"
echo "   2. SSH to device:        ssh root@<device_ip>"
echo "   3. Install:              dpkg -i /tmp/*.deb"
echo "   4. Respring:             killall -9 SpringBoard"
