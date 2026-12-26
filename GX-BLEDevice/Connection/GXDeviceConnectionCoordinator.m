#import "GXDeviceConnectionCoordinator.h"

#import "GXBLEScanner.h"
#import "GXBLEWiFiClient.h"
#import "GXWiFiConnector.h"

static NSString * const GXDeviceGatewayAddress = @"192.168.18.1";

@interface GXDeviceConnectionCoordinator ()

@property (nonatomic, strong) GXBLEWiFiClient *client;
@property (nonatomic, strong) GXBLEScanner *scanner;
@property (nonatomic, strong) GXWiFiConnector *wifiConnector;

@end

@implementation GXDeviceConnectionCoordinator

- (instancetype)init {
    self = [super init];
    if (self != nil) {
        _client = [[GXBLEWiFiClient alloc] init];
        _scanner = [[GXBLEScanner alloc] init];
        _wifiConnector = [[GXWiFiConnector alloc] init];
    }
    return self;
}

- (void)readConnectedDeviceWithCompletion:(GXConnectedDeviceCompletion)completion {
    [GXWiFiConnector readCurrentGatewayAddressWithCompletion:^(NSString * _Nullable gatewayAddress) {
        completion([gatewayAddress isEqualToString:GXDeviceGatewayAddress] ? gatewayAddress : nil);
    }];
}

- (void)connectToNearestDeviceWithProgress:(GXDeviceConnectionProgress)progress
                               completion:(GXDeviceConnectionCompletion)completion {
    progress(@"正在搜索附近的设备…");
    __weak typeof(self) weakSelf = self;
    [self.scanner scanForNearestDeviceWithCompletion:^(CBCentralManager *central, CBPeripheral *device,
                                                      NSString *ssid, NSError *error) {
        if (!device || !ssid.length) {
            completion(nil, error);
            return;
        }

        GXBLEWiFiClient *client = weakSelf.client;
        client.onChange = progress;
        [client readPasswordFromDevice:device central:central
                            completion:^(NSString *password, NSString *failure) {
            weakSelf.client.onChange = nil;
            if (failure) {
                NSError *readError = [NSError errorWithDomain:GXBLEScanErrorDomain
                                                        code:GXBLEScanErrorReadFailed
                                                    userInfo:@{ NSLocalizedDescriptionKey: failure }];
                completion(nil, readError);
                return;
            }
            progress([NSString stringWithFormat:@"正在加入 %@…", ssid]);
            [weakSelf.wifiConnector joinNetworkWithSSID:ssid
                                             passphrase:password
                                expectedGatewayAddress:GXDeviceGatewayAddress
                                            completion:completion];
        }];
    }];
}

@end
