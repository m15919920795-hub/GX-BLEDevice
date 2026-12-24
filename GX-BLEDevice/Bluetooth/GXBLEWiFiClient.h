#import <Foundation/Foundation.h>
#import "GXBLEFrame.h"

@class CBCentralManager, CBPeripheral, CBUUID;

typedef void (^GXCredentialsCompletion)(NSString *ssid, NSString *password, NSString *failure);

// 所有回调均在主线程执行。
@interface GXBLEWiFiClient : NSObject
@property (nonatomic, copy) void (^onChange)(NSString *status);
@property (nonatomic, copy) void (^onRead)(GXWiFiCommand command, NSString *value);
@property (nonatomic, readonly) NSArray<NSString *> *devices;
@property (nonatomic, readonly) BOOL ready;
@property (nonatomic, readonly) BOOL busy;
+ (CBUUID *)serviceUUID;
- (void)readCredentialsFromDevice:(CBPeripheral *)device
                          central:(CBCentralManager *)central
                       completion:(GXCredentialsCompletion)completion;
- (void)scan;
- (void)connectAtIndex:(NSUInteger)index;
- (void)send:(GXWiFiCommand)command value:(NSString *)value;
- (void)stop;
@end
