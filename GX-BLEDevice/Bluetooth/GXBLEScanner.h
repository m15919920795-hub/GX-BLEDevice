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
                                    NSError * _Nullable error);

@interface GXBLEScanner : NSObject

// 扫描成功后将管理器和选中的外设交给调用方连接。
- (void)scanForNearestDeviceWithCompletion:(GXBLEScanCompletion)completion;

@end

NS_ASSUME_NONNULL_END
