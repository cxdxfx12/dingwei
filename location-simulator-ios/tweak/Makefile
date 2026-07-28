# LocationSim Tweak - Theos Makefile
# 系统级 iOS 定位伪造插件

THEOS_DEVICE_IP = localhost
ARCHS = arm64 arm64e
TARGET = iphone:clang:latest:14.0

# 包含 Theos 构建系统
include $(THEOS)/makefiles/common.mk

# Tweak 名称
TWEAK_NAME = LocationFaker

# 源文件
LocationFaker_FILES = Tweak.x
LocationFaker_CFLAGS = -fobjc-arc
LocationFaker_FRAMEWORKS = UIKit CoreLocation Foundation
LocationFaker_PRIVATE_FRAMEWORKS = CoreLocation
LocationFaker_INSTALL_PATH = /usr/lib/TweakInject

# 过滤 Bundle (注入的进程)
LocationFaker_FILTER_BUNDLES = com.apple.locationd

# 首选项 Bundle
BUNDLE_NAME = LocationFakerPrefs
LocationFakerPrefs_FILES = Preferences.m
LocationFakerPrefs_FRAMEWORKS = UIKit
LocationFakerPrefs_PRIVATE_FRAMEWORKS = Preferences
LocationFakerPrefs_INSTALL_PATH = /Library/PreferenceBundles

include $(THEOS_MAKE_PATH)/bundle.mk
include $(THEOS_MAKE_PATH)/tweak.mk

# 打包后的安装
after-install::
	install.exec "killall -9 SpringBoard; killall -9 locationd"
