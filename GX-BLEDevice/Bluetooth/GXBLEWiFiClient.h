#import <Foundation/Foundation.h>
#import "GXBLEFrame.h"

@class CBCentralManager, CBPeripheral, CBUUID;

typedef void (^GXPasswordCompletion)(NSString *password, NSString *failure);

// 所有回调均在主线程执行。
@interface GXBLEWiFiClient : NSObject
@property (nonatomic, copy) void (^onChange)(NSString *status);
@property (nonatomic, copy) void (^onRead)(GXWiFiCommand command, NSString *value);
@property (nonatomic, readonly) NSArray<NSString *> *devices;
@property (nonatomic, readonly) BOOL ready;
@property (nonatomic, readonly) BOOL busy;
+ (CBUUID *)serviceUUID;
- (void)readPasswordFromDevice:(CBPeripheral *)device
                       central:(CBCentralManager *)central
                    completion:(GXPasswordCompletion)completion;
- (void)scan;
- (void)connectAtIndex:(NSUInteger)index;
- (void)send:(GXWiFiCommand)command value:(NSString *)value;
- (void)stop;
@end
