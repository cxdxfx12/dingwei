#!/bin/bash
# ============================================================
# LocationFaker - 一键构建 .deb 安装包
#
# 用法:
#   chmod +x scripts/build_deb.sh
#   ./scripts/build_deb.sh
#
# 产物: build/LocationFaker_1.0.0_iphoneos-arm.deb
#
# 前置条件 (macOS):
#   1. Xcode + Command Line Tools
#   2. dpkg (brew install dpkg) 或使用内置打包方式
# ============================================================
set -e

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"
BUILD_DIR="$PROJECT_DIR/build"
DEB_ROOT="$BUILD_DIR/deb-root"
TWEAK_SRC="$PROJECT_DIR/tweak"

echo "🔨 LocationFaker - Building .deb package"
echo "============================================"

# 清理旧构建
rm -rf "$BUILD_DIR"
mkdir -p "$DEB_ROOT"/{DEBIAN,var/jb/usr/lib/TweakInject,var/jb/Library/PreferenceLoader/Preferences}

# ---- 编译 dylib ----
echo ""
echo "📦 Step 1: Compiling LocationFaker.dylib..."

if command -v xcrun &>/dev/null; then
    SDK_PATH=$(xcrun --sdk iphoneos --show-sdk-path)
    echo "   SDK: $SDK_PATH"

    # 编译纯 C 版本 (推荐 - 无需 Theos)
    clang \
        -arch arm64 \
        -arch arm64e \
        -isysroot "$SDK_PATH" \
        -mios-version-min=14.0 \
        -dynamiclib \
        -o "$DEB_ROOT/var/jb/usr/lib/TweakInject/LocationFaker.dylib" \
        "$TWEAK_SRC/Tweak.c" \
        -framework CoreLocation \
        -framework Foundation \
        -install_name /usr/lib/TweakInject/LocationFaker.dylib \
        -Wl,-dead_strip \
        -O2

    # 签名
    if command -v ldid &>/dev/null; then
        ldid -S "$DEB_ROOT/var/jb/usr/lib/TweakInject/LocationFaker.dylib"
    else
        echo "   ⚠️  ldid not found, skipping sign (install with: brew install ldid)"
    fi

    echo "   ✅ dylib compiled: $(file "$DEB_ROOT/var/jb/usr/lib/TweakInject/LocationFaker.dylib")"
else
    echo "   ❌ xcrun not found! This must be run on macOS with Xcode installed."
    echo ""
    echo "   Alternative: Use Theos"
    echo "   cd tweak && make package FINALPACKAGE=1"
    exit 1
fi

# ---- 复制配置 ----
echo ""
echo "📋 Step 2: Copying configuration files..."

# Filter plist (告诉 Substrate 注入哪些进程)
cp "$TWEAK_SRC/LocationFaker.plist" "$DEB_ROOT/var/jb/usr/lib/TweakInject/"

# PreferenceLoader plist (在设置 App 中显示)
cp "$TWEAK_SRC/Resources/LocationFaker.plist" "$DEB_ROOT/var/jb/Library/PreferenceLoader/Preferences/"

echo "   ✅ Config files copied"

# ---- 创建 DEBIAN 元数据 ----
echo ""
echo "📝 Step 3: Creating DEBIAN metadata..."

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
echo "📱 请在 设置 → LocationFaker 中配置目标坐标"
echo "   设置后所有 App 读取的 GPS 坐标将被替换"
# 重启定位服务使 hook 生效
launchctl kickstart -k system/com.apple.locationd 2>/dev/null || true
exit 0
POST
chmod +x "$DEB_ROOT/DEBIAN/postinst"

cat > "$DEB_ROOT/DEBIAN/prerm" << 'PRE'
#!/bin/bash
echo "LocationFaker: 正在卸载..."
exit 0
PRE
chmod +x "$DEB_ROOT/DEBIAN/prerm"

echo "   ✅ Metadata created"

# ---- 打包 .deb ----
echo ""
echo "📦 Step 4: Packaging .deb..."

DEB_FILE="$BUILD_DIR/LocationFaker_1.0.0_iphoneos-arm.deb"

if command -v dpkg-deb &>/dev/null; then
    dpkg-deb -b "$DEB_ROOT" "$DEB_FILE"
else
    # 手动打包 (不依赖 dpkg)
    cd "$DEB_ROOT"
    find . -type f ! -path "./DEBIAN/*" | sed 's|^./||' | while read f; do
        echo "   + $f"
    done

    # 创建 control.tar.gz
    cd DEBIAN
    tar czf "$BUILD_DIR/control.tar.gz" ./*
    cd "$DEB_ROOT"

    # 创建 data.tar.gz (排除 DEBIAN)
    tar czf "$BUILD_DIR/data.tar.gz" --exclude=DEBIAN ./*

    # 使用 ar 打包
    cd "$BUILD_DIR"
    echo "2.0" > debian-binary
    ar r "$DEB_FILE" debian-binary control.tar.gz data.tar.gz 2>/dev/null || {
        # ar 可能不可用，尝试使用 tar 作为后备
        echo "   ⚠️  'ar' not available, creating tar.gz fallback..."
        tar czf "${DEB_FILE%.deb}.tar.gz" -C "$DEB_ROOT" .
        echo "   📦 Created: ${DEB_FILE%.deb}.tar.gz (extract on device with: tar xzf ...)"
        rm -f debian-binary control.tar.gz data.tar.gz
        echo ""
        echo "✅ Build complete (fallback format)!"
        echo "   📁 $BUILD_DIR"
        ls -la "$BUILD_DIR"
        exit 0
    }

    rm -f debian-binary control.tar.gz data.tar.gz
fi

echo ""
echo "============================================"
echo "✅ Build complete!"
echo ""
echo "📁 Package: $DEB_FILE"
ls -la "$DEB_FILE"
echo ""
echo "📱 安装到越狱设备:"
echo ""
echo "   方式 1 - SSH:"
echo "   scp $DEB_FILE root@<iPhone_IP>:/tmp/"
echo "   ssh root@<iPhone_IP> 'dpkg -i /tmp/LocationFaker_*.deb && killall -9 SpringBoard'"
echo ""
echo "   方式 2 - Filza:"
echo "   1. 把 .deb 传到手机 (AirDrop / 微信 / iCloud)"
echo "   2. 在 Filza 中打开 .deb 文件"
echo "   3. 点击右上角「安装」"
echo "   4. Respring"
echo ""
echo "   方式 3 - Sileo/Zebra:"
echo "   直接点击 .deb 文件用包管理器打开安装"
echo ""
echo "📋 安装后前往: 设置 → LocationFaker → 配置坐标 → 应用"
echo "============================================"
