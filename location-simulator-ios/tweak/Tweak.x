/*
 * LocationFaker - iOS 系统级定位伪造插件
 *
 * 工作原理：
 *   1. Hook CLLocationManager 的定位回调方法
 *   2. Hook CLLocation 的 coordinate 属性
 *   3. 当启用伪造时，替换所有通过 CoreLocation 获取的坐标为配置的目标坐标
 *
 * 注入目标：
 *   - locationd (系统定位守护进程)
 *   - 所有调用 CoreLocation 的 App
 *
 * 控制方式：
 *   - 通过 Settings 面板配置目标坐标
 *   - 通过 CCModule (控制中心) 快速开关
 *   - 或通过 LocationSim App 的 URL Scheme 控制
 */

#import <CoreLocation/CoreLocation.h>
#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>

// ============================================================
// 配置管理 - 从 UserDefaults 读取目标坐标
// ============================================================

static NSString *const kPrefsDomain = @"com.locationsim.locationfaker";
static NSString *const kEnabledKey = @"enabled";
static NSString *const kLatitudeKey = @"latitude";
static NSString *const kLongitudeKey = @"longitude";
static NSString *const kModeKey = @"mode"; // "fixed" | "route" | "random"

// ============================================================
// 伪造坐标生成
// ============================================================

@interface LocationFakerConfig : NSObject
+ (instancetype)shared;
@property (nonatomic) BOOL enabled;
@property (nonatomic) double latitude;
@property (nonatomic) double longitude;
@property (nonatomic, copy) NSString *mode;
- (void)reload;
@end

@implementation LocationFakerConfig

+ (instancetype)shared {
    static LocationFakerConfig *instance = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        instance = [[LocationFakerConfig alloc] init];
        [instance reload];
    });
    return instance;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        _enabled = NO;
        _latitude = 31.2304;   // 默认：上海
        _longitude = 121.4737;
        _mode = @"fixed";
    }
    return self;
}

- (void)reload {
    CFPreferencesAppSynchronize((__bridge CFStringRef)kPrefsDomain);

    Boolean valid;
    Boolean enabled = CFPreferencesGetAppBooleanValue(
        (__bridge CFStringRef)kEnabledKey,
        (__bridge CFStringRef)kPrefsDomain, &valid);
    if (valid) self.enabled = enabled;

    double lat = CFPreferencesGetAppDoubleValue(
        (__bridge CFStringRef)kLatitudeKey,
        (__bridge CFStringRef)kPrefsDomain, &valid);
    if (valid) self.latitude = lat;

    double lon = CFPreferencesGetAppDoubleValue(
        (__bridge CFStringRef)kLongitudeKey,
        (__bridge CFStringRef)kPrefsDomain, &valid);
    if (valid) self.longitude = lon;

    CFStringRef mode = CFPreferencesCopyAppValue(
        (__bridge CFStringRef)kModeKey,
        (__bridge CFStringRef)kPrefsDomain);
    if (mode) {
        self.mode = (__bridge_transfer NSString *)mode;
    }
}

@end

// ============================================================
// CLLocation Hook - 替换坐标
// ============================================================

%hook CLLocation

// Hook coordinate 属性 getter
- (CLLocationCoordinate2D)coordinate {
    LocationFakerConfig *config = [LocationFakerConfig shared];

    if (!config.enabled) {
        return %orig;
    }

    // 重新加载配置（允许 App 运行时修改）
    [config reload];

    // 返回伪造坐标
    CLLocationCoordinate2D fake;
    fake.latitude = config.latitude;
    fake.longitude = config.longitude;

    // 添加微量随机偏移（模拟真实 GPS 漂移）
    if ([config.mode isEqualToString:@"random"]) {
        double jitter = (double)arc4random_uniform(100) / 10000000.0; // ~10m 范围
        fake.latitude += jitter;
        jitter = (double)arc4random_uniform(100) / 10000000.0;
        fake.longitude += jitter;
    }

    return fake;
}

%end

// ============================================================
// CLLocationManager Hook - 拦截定位回调
// ============================================================

%hook CLLocationManager

// Hook didUpdateLocations 回调
- (void)startUpdatingLocation {
    LocationFakerConfig *config = [LocationFakerConfig shared];

    if (config.enabled) {
        // 伪造模式下仍启动定位服务（保留权限状态）
        // 但实际的回调会被我们的 Hook 拦截
    }

    %orig;
}

// Hook 定位更新 - 替换为伪造位置
/*
 * 注意：didUpdateLocations 的 Hook 需要在 App 进程中生效。
 * 但由于我们主要注入 locationd，所有通过 locationd 获取的
 * 定位数据都会被替换。
 *
 * 对于直接使用 CLLocationManager 的 App，这些 App 自身
 * 也需要被注入。可以通过更新 Filter 文件来扩展注入范围。
 */

%end

// ============================================================
// CLLocationManagerDelegate Hook
// ============================================================

// 为所有实现了 CLLocationManagerDelegate 的类添加 Hook
// 当 delegate 收到定位更新时，替换为伪造坐标

%group LocationDelegateHooks

// 拦截定位更新回调（通用 delegate hook）
%hook NSObject

- (void)locationManager:(CLLocationManager *)manager
     didUpdateLocations:(NSArray<CLLocation *> *)locations {

    LocationFakerConfig *config = [LocationFakerConfig shared];

    if (config.enabled && locations.count > 0) {
        // 创建伪造的 CLLocation
        CLLocation *fakeLocation = [[CLLocation alloc]
            initWithCoordinate:CLLocationCoordinate2DMake(config.latitude, config.longitude)
            altitude:0
            horizontalAccuracy:5.0  // 模拟良好 GPS 精度
            verticalAccuracy:10.0
            timestamp:[NSDate date]];

        // 替换整个 locations 数组
        locations = @[fakeLocation];
    }

    %orig(manager, locations);
}

- (void)locationManager:(CLLocationManager *)manager
        didUpdateToLocation:(CLLocation *)newLocation
        fromLocation:(CLLocation *)oldLocation {

    LocationFakerConfig *config = [LocationFakerConfig shared];

    if (config.enabled) {
        CLLocation *fakeLocation = [[CLLocation alloc]
            initWithCoordinate:CLLocationCoordinate2DMake(config.latitude, config.longitude)
            altitude:newLocation.altitude
            horizontalAccuracy:5.0
            verticalAccuracy:10.0
            timestamp:[NSDate date]];
        newLocation = fakeLocation;
    }

    %orig(manager, newLocation, oldLocation);
}

%end

%ctor {
    // 初始化时加载配置
    [[LocationFakerConfig shared] reload];

    // 根据是否启用决定是否加载 delegate hooks
    // delegate hooks 更激进，可能影响电池寿命
    // 仅在需要广泛兼容时启用

    if ([[LocationFakerConfig shared] enabled]) {
        %init(LocationDelegateHooks);
    }

    // 注册配置变更通知
    CFNotificationCenterAddObserver(
        CFNotificationCenterGetDarwinNotifyCenter(),
        NULL,
        ConfigChangedCallback,
        CFSTR("com.locationsim.locationfaker/configChanged"),
        NULL,
        CFNotificationSuspensionBehaviorDeliverImmediately
    );
}

// 配置变更回调
static void ConfigChangedCallback(CFNotificationCenterRef center,
                                   void *observer,
                                   CFStringRef name,
                                   const void *object,
                                   CFDictionaryRef userInfo) {
    [[LocationFakerConfig shared] reload];
}
