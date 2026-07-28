/*
 * LocationFaker 首选项面板
 * 在 iOS 设置 App 中显示配置界面
 */

#import <Preferences/Preferences.h>
#import <UIKit/UIKit.h>

@interface LocationFakerSettingsController : PSListController
@end

@implementation LocationFakerSettingsController

- (NSArray *)specifiers {
    if (_specifiers == nil) {
        _specifiers = [self loadSpecifiersFromPlistName:@"LocationFaker" target:self];
    }
    return _specifiers;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"LocationFaker";

    // 创建右上角应用按钮
    UIBarButtonItem *applyButton = [[UIBarButtonItem alloc]
        initWithTitle:@"应用"
        style:UIBarButtonItemStyleDone
        target:self
        action:@selector(applySettings)];
    self.navigationItem.rightBarButtonItem = applyButton;
}

- (void)applySettings {
    // 发送 Darwin 通知，让 tweak 重新加载配置
    CFNotificationCenterPostNotification(
        CFNotificationCenterGetDarwinNotifyCenter(),
        CFSTR("com.locationsim.locationfaker/configChanged"),
        NULL, NULL, YES);

    // 显示确认
    UIAlertController *alert = [UIAlertController
        alertControllerWithTitle:@"LocationFaker"
        message:@"定位伪造配置已应用。\n新坐标将在 App 下次请求定位时生效。"
        preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"确定" style:UIAlertActionStyleDefault handler:nil]];
    [self presentViewController:alert animated:YES completion:nil];
}

// 获取当前状态
- (id)readPreferenceValue:(PSSpecifier *)specifier {
    NSDictionary *defaults = @{
        @"enabled": @(NO),
        @"latitude": @(31.2304),
        @"longitude": @(121.4737),
        @"mode": @"fixed",
    };

    NSString *key = [specifier propertyForKey:@"key"];
    id value = [[NSUserDefaults standardUserDefaults] objectForKey:key];
    return value ?: defaults[key];
}

// 保存配置
- (void)setPreferenceValue:(id)value specifier:(PSSpecifier *)specifier {
    NSString *key = [specifier propertyForKey:@"key"];
    [[NSUserDefaults standardUserDefaults] setObject:value forKey:key];

    // 同步到 /var/mobile/Library/Preferences/
    CFStringRef appID = CFSTR("com.locationsim.locationfaker");
    CFPreferencesSetAppValue((__bridge CFStringRef)key, (__bridge CFPropertyListRef)value, appID);
}
@end
