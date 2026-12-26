#import <Foundation/Foundation.h>

@class CBCentralManager, CBPeripheral;

NS_ASSUME_NONNULL_BEGIN

FOUNDATION_EXPORT NSErrorDomain const GXBLEScanErrorDomain;

typedef NS_ENUM(NSInteger, GXBLEScanErrorCode) {
    GXBLEScanErrorPoweredOff = 1,
    GXBLEScanErrorUnauthorized,
    GXBLEScanErrorUnsupported,
    GXBLEScanErrorInterrupted,
    GXBLEScanErrorNoDevice,
    GXBLEScanErrorReadFailed,
};

typedef void (^GXBLEScanCompletion)(CBCentralManager * _Nullable central,
                                    CBPeripheral * _Nullable device,
                                    NSString * _Nullable ssid,
                                    NSError * _Nullable error);

@interface GXBLEScanner : NSObject

// 返回同一外设及其广播中的完整 Wi-Fi 名称。
- (void)scanForNearestDeviceWithCompletion:(GXBLEScanCompletion)completion;

@end

NS_ASSUME_NONNULL_END
