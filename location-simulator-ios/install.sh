#!/bin/bash
# ============================================================
# LocationFaker - 一键编译+打包+安装
#
# 用法 (在 Mac 上):
#   chmod +x install.sh
#   ./install.sh                    # 仅构建 .deb
#   ./install.sh --install <IP>     # 构建并 SSH 安装到设备
# ============================================================
set -e

RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'; NC='\033[0m'
INSTALL_MODE=false; DEVICE_IP=""

[[ "$1" == "--install" && -n "$2" ]] && { INSTALL_MODE=true; DEVICE_IP="$2"; }

echo -e "${GREEN}"
echo "╔══════════════════════════════════════════╗"
echo "║   📍 LocationFaker - iOS 定位伪造插件    ║"
echo "║   v1.0.0  |  系统级 GPS 修改             ║"
echo "╚══════════════════════════════════════════╝"
echo -e "${NC}"

# ---- 环境检查 ----
echo "🔍 Checking environment..."

if ! command -v xcrun &>/dev/null; then
    echo -e "${RED}❌ Xcode Command Line Tools not found!${NC}"
    echo "   Install: xcode-select --install"
    exit 1
fi

SDK_PATH=$(xcrun --sdk iphoneos --show-sdk-path)
echo -e "   ${GREEN}✅${NC} Xcode SDK: $SDK_PATH"

# ---- 编译 dylib ----
echo ""
echo "🔨 Compiling LocationFaker.dylib..."

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
BUILD_DIR="$SCRIPT_DIR/build"
DEB_ROOT="$BUILD_DIR/deb-root"
TWEAK_DIR="$SCRIPT_DIR/tweak"

rm -rf "$BUILD_DIR"
mkdir -p "$DEB_ROOT"/{DEBIAN,var/jb/usr/lib/TweakInject,var/jb/Library/PreferenceLoader/Preferences}

clang \
    -arch arm64 -arch arm64e \
    -isysroot "$SDK_PATH" \
    -mios-version-min=14.0 \
    -dynamiclib \
    -o "$DEB_ROOT/var/jb/usr/lib/TweakInject/LocationFaker.dylib" \
    "$TWEAK_DIR/Tweak.c" \
    -framework CoreLocation -framework Foundation \
    -install_name /usr/lib/TweakInject/LocationFaker.dylib \
    -Wl,-dead_strip -O2

# 签名 (如果 ldid 可用)
command -v ldid &>/dev/null && ldid -S "$DEB_ROOT/var/jb/usr/lib/TweakInject/LocationFaker.dylib"

DYLIB_SIZE=$(ls -lh "$DEB_ROOT/var/jb/usr/lib/TweakInject/LocationFaker.dylib" | awk '{print $5}')
echo -e "   ${GREEN}✅${NC} dylib compiled ($DYLIB_SIZE)"

# ---- 复制配置 ----
echo ""
echo "📋 Copying configuration files..."
cp "$TWEAK_DIR/LocationFaker.plist" "$DEB_ROOT/var/jb/usr/lib/TweakInject/"
cp "$TWEAK_DIR/Resources/LocationFaker.plist" "$DEB_ROOT/var/jb/Library/PreferenceLoader/Preferences/"
echo -e "   ${GREEN}✅${NC} Done"

# ---- DEBIAN 元数据 ----
cat > "$DEB_ROOT/DEBIAN/control" << 'CTRL'
Package: com.locationsim.locationfaker
Name: LocationFaker
Version: 1.0.0
Architecture: iphoneos-arm
Description: 系统级 iOS 定位伪造插件 - Hook CoreLocation 修改所有 App 读取的 GPS 坐标
Maintainer: LocationSim
Author: LocationSim
Section: Tweaks
Depends: mobilesubstrate, firmware (>= 14.0)
CTRL

cat > "$DEB_ROOT/DEBIAN/postinst" << 'POST'
#!/bin/bash
echo "✅ LocationFaker 安装完成!"
echo "📱 前往: 设置 → LocationFaker 配置坐标"
launchctl kickstart -k system/com.apple.locationd 2>/dev/null || true
exit 0
POST
chmod 0755 "$DEB_ROOT/DEBIAN/postinst"

cat > "$DEB_ROOT/DEBIAN/prerm" << 'PRE'
#!/bin/bash
exit 0
PRE
chmod 0755 "$DEB_ROOT/DEBIAN/prerm"

# ---- 构建 .deb ----
echo ""
echo "📦 Building .deb package..."

cd "$DEB_ROOT/DEBIAN" && tar czf "$BUILD_DIR/control.tar.gz" ./*
cd "$DEB_ROOT" && tar czf "$BUILD_DIR/data.tar.gz" --exclude=DEBIAN ./*
echo "2.0" > "$BUILD_DIR/debian-binary"

DEB_FILE="$BUILD_DIR/LocationFaker_1.0.0_iphoneos-arm.deb"
cd "$BUILD_DIR"
ar r "$DEB_FILE" debian-binary control.tar.gz data.tar.gz
rm -f debian-binary control.tar.gz data.tar.gz

echo -e "   ${GREEN}✅${NC} Built: $DEB_FILE ($(ls -lh "$DEB_FILE" | awk '{print $5}'))"

# ---- 安装到设备 ----
if $INSTALL_MODE; then
    echo ""
    echo "📱 Installing to device ($DEVICE_IP)..."
    scp "$DEB_FILE" "root@${DEVICE_IP}:/tmp/" || {
        echo -e "${RED}❌ SCP failed! Check IP and SSH access${NC}"
        exit 1
    }
    ssh "root@${DEVICE_IP}" "dpkg -i /tmp/LocationFaker_*.deb && killall -9 SpringBoard" || {
        echo -e "${YELLOW}⚠️  Install may have failed. Try manually:${NC}"
        echo "   ssh root@${DEVICE_IP}"
        echo "   dpkg -i /tmp/LocationFaker_*.deb"
        echo "   killall -9 SpringBoard"
        exit 1
    }
    echo -e "${GREEN}✅ Installed! Device respringing...${NC}"
fi

echo ""
echo -e "${GREEN}============================================${NC}"
echo -e "${GREEN}✅ LocationFaker 构建完成!${NC}"
echo ""
echo "📁 产物: $DEB_FILE"
echo ""
echo "📱 安装方式:"
echo "   • SCP:    scp $DEB_FILE root@<IP>:/tmp/"
echo "   • Filza:  把 .deb 传到手机 → Filza 打开 → 安装"
echo "   • Sileo:  用包管理器直接安装 .deb"
echo ""
echo "📋 安装后: 设置 → LocationFaker → 配置目标坐标"
echo -e "${GREEN}============================================${NC}"
