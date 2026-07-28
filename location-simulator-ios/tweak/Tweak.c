/*
 * LocationFaker - 纯 C 版本（无需 Logos/Theos 预处理）
 * 使用 Cydia Substrate C API 直接 Hook CoreLocation
 *
 * 编译 (macOS):
 *   clang -arch arm64 -isysroot $(xcrun --sdk iphoneos --show-sdk-path)
 *         -dynamiclib -o LocationFaker.dylib Tweak.c
 *         -framework CoreLocation -framework Foundation
 *         -F$(xcrun --sdk iphoneos --show-sdk-path)/System/Library/Frameworks
 *         -install_name /usr/lib/TweakInject/LocationFaker.dylib
 */

#include <CoreLocation/CoreLocation.h>
#include <Foundation/Foundation.h>
#include <objc/runtime.h>
#include <objc/message.h>
#include <dlfcn.h>

// ============================================================
// 简易 MSHookFunction 替代（直接使用 method swizzling）
// ============================================================

static IMP original_coordinate_imp = NULL;

static CLLocationCoordinate2D hooked_coordinate(id self, SEL _cmd) {
    // 从 UserDefaults 读取目标坐标
    CFStringRef appID = CFSTR("com.locationsim.locationfaker");
    CFPreferencesAppSynchronize(appID);

    Boolean valid;
    Boolean enabled = CFPreferencesGetAppBooleanValue(CFSTR("enabled"), appID, &valid);

    if (!valid || !enabled) {
        // 未启用，调用原始实现
        CLLocationCoordinate2D (*orig)(id, SEL) = (void *)original_coordinate_imp;
        return orig(self, _cmd);
    }

    double lat = CFPreferencesGetAppDoubleValue(CFSTR("latitude"), appID, &valid);
    if (!valid) lat = 31.2304;

    double lon = CFPreferencesGetAppDoubleValue(CFSTR("longitude"), appID, &valid);
    if (!valid) lon = 121.4737;

    CFStringRef mode = CFPreferencesCopyAppValue(CFSTR("mode"), appID);
    if (mode) {
        CFRelease(mode);
    }

    CLLocationCoordinate2D fake;
    fake.latitude = lat;
    fake.longitude = lon;
    return fake;
}

// ============================================================
// 初始化 - 交换 CLLocation 的 coordinate 方法
// ============================================================

__attribute__((constructor))
static void LocationFakerInit(void) {
    // 获取 CLLocation 类
    Class clazz = objc_getClass("CLLocation");
    if (!clazz) return;

    // 获取 coordinate 方法的 selector
    SEL sel = sel_registerName("coordinate");

    // 获取原始实现
    Method method = class_getInstanceMethod(clazz, sel);
    if (!method) return;

    original_coordinate_imp = method_getImplementation(method);

    // 替换为我们的实现
    IMP new_imp = imp_implementationWithBlock(^(id self) {
        return hooked_coordinate(self, sel);
    });

    method_setImplementation(method, new_imp);

    NSLog(@"[LocationFaker] ✅ Hook installed on CLLocation.coordinate");
}
