#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

FOUNDATION_EXPORT NSErrorDomain const GXWiFiErrorDomain;

typedef NS_ENUM(NSInteger, GXWiFiErrorCode) {
    GXWiFiErrorJoinCancelled = 1,
    GXWiFiErrorJoinFailed,
    GXWiFiErrorGatewayUnavailable,
    GXWiFiErrorUnexpectedGateway,
};

typedef void (^GXWiFiGatewayCompletion)(NSString * _Nullable gatewayAddress);
typedef void (^GXWiFiConnectionCompletion)(NSString * _Nullable gatewayAddress, NSError * _Nullable error);

@interface GXWiFiConnector : NSObject

// 当前 Wi-Fi 的网关匹配，或网关未知且设备在本地子网时，返回设备地址。
+ (void)checkDeviceAddress:(NSString *)deviceAddress completion:(GXWiFiGatewayCompletion)completion;

// 在主线程申请加入设备热点，密码为空时使用开放热点，等 iOS 更新到指定的 IPv4 网关。
- (void)joinNetworkWithSSID:(NSString *)ssid
                 passphrase:(NSString *)passphrase
     expectedGatewayAddress:(NSString *)expectedGatewayAddress
                 completion:(GXWiFiConnectionCompletion)completion;

@end

NS_ASSUME_NONNULL_END
