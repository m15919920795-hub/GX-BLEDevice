#import "GXBLEWiFiClient.h"
#import <CoreBluetooth/CoreBluetooth.h>

static CBUUID *GXUUID(NSString *suffix) {
    return [CBUUID UUIDWithString:[@"00000000-3728-0000-0000-56340000" stringByAppendingString:suffix]];
}

@interface GXBLEWiFiClient () <CBCentralManagerDelegate, CBPeripheralDelegate>
@end

@implementation GXBLEWiFiClient {
    CBCentralManager *_central;
    NSMutableArray<CBPeripheral *> *_found;
    NSMutableArray<NSString *> *_names;
    CBPeripheral *_device;
    CBCharacteristic *_write;
    CBCharacteristic *_notify;
    NSTimer *_timer;
    uint8_t _sequence;
    GXWiFiCommand _command;
    NSData *_request;
    NSMutableData *_received;
    NSUInteger _attempt;
    NSUInteger _sent;
    BOOL _waitingForWrite;
    BOOL _subscribed;
    GXCredentialsCompletion _credentialsCompletion;
    NSString *_ssid;
}

+ (CBUUID *)serviceUUID { return GXUUID(@"BBAA"); }

- (NSArray<NSString *> *)devices { return [_names copy]; }
- (BOOL)ready { return _subscribed; }
- (BOOL)busy { return _request != nil; }

- (void)stop {
    [_timer invalidate];
    _timer = nil;
    _device.delegate = nil;
    _central.delegate = nil;
    if (_central.state == CBManagerStatePoweredOn) {
        [_central stopScan];
        if (_device) [_central cancelPeripheralConnection:_device];
    }
    _central = nil;
    _credentialsCompletion = nil;
    _ssid = nil;
    _subscribed = NO;
    _device = nil;
    _found = nil;
    _names = nil;
    _write = nil;
    _notify = nil;
    _request = nil;
    _received = nil;
    _waitingForWrite = NO;
}

- (void)disconnect:(NSString *)reason {
    GXCredentialsCompletion completion = _credentialsCompletion;
    [self stop];
    if (completion) completion(nil, nil, reason);
    else self.onChange(reason);
}

- (void)scan {
    [self stop];
    _found = [NSMutableArray array];
    _names = [NSMutableArray array];
    self.onChange(@"正在启动蓝牙…");
    _central = [[CBCentralManager alloc] initWithDelegate:self queue:nil];
}

- (void)centralManagerDidUpdateState:(CBCentralManager *)central {
    if (central != _central) return;
    switch (central.state) {
        case CBManagerStatePoweredOn:
            if (_device || central.isScanning) return;
            [central scanForPeripheralsWithServices:nil options:nil];
            self.onChange(@"请选择要配置的设备");
            break;
        case CBManagerStateUnknown: break;
        case CBManagerStateUnauthorized: [self disconnect:@"请在系统设置中允许蓝牙访问"]; break;
        case CBManagerStatePoweredOff: [self disconnect:@"请打开蓝牙后重新扫描"]; break;
        default: [self disconnect:@"蓝牙暂不可用，请重新扫描"]; break;
    }
}

- (void)centralManager:(CBCentralManager *)central didDiscoverPeripheral:(CBPeripheral *)peripheral
     advertisementData:(NSDictionary *)ad RSSI:(NSNumber *)RSSI {
    if (central != _central || _device || [_found containsObject:peripheral]) return;
    NSNumber *connectable = ad[CBAdvertisementDataIsConnectable];
    if (connectable && !connectable.boolValue) return;
    NSString *name = ad[CBAdvertisementDataLocalNameKey] ?: peripheral.name;
    if (!name.length && ![ad[CBAdvertisementDataServiceUUIDsKey] containsObject:GXUUID(@"BBAA")]) return;
    [_found addObject:peripheral];
    [_names addObject:[NSString stringWithFormat:@"%@ · %@ · %@ dBm", name ?: @"BK7252N",
                       [peripheral.identifier.UUIDString substringToIndex:6], RSSI]];
    self.onChange(@"请选择要配置的设备");
}

- (void)connectAtIndex:(NSUInteger)index {
    if (_device || index >= _found.count) return;
    [_central stopScan];
    [self connectDevice:_found[index]];
}

- (void)readCredentialsFromDevice:(CBPeripheral *)device
                          central:(CBCentralManager *)central
                       completion:(GXCredentialsCompletion)completion {
    [self stop];
    _credentialsCompletion = [completion copy];
    _central = central;
    _central.delegate = self;
    if (_central.state != CBManagerStatePoweredOn) {
        [self disconnect:@"蓝牙不可用，请重新搜索"];
        return;
    }
    [self connectDevice:device];
}

- (void)connectDevice:(CBPeripheral *)device {
    _device = device;
    _device.delegate = self;
    [_central connectPeripheral:_device options:nil];
    self.onChange(@"正在连接并开启通知…");
    __weak typeof(self) weakSelf = self;
    _timer = [NSTimer scheduledTimerWithTimeInterval:12 repeats:NO block:^(NSTimer *timer) {
        [weakSelf disconnect:@"连接超时，请重新扫描"];
    }];
}

- (void)centralManager:(CBCentralManager *)central didFailToConnectPeripheral:(CBPeripheral *)p error:(NSError *)error {
    if (central == _central && p == _device) [self disconnect:@"连接失败，请重新扫描"];
}

- (void)centralManager:(CBCentralManager *)central didDisconnectPeripheral:(CBPeripheral *)p error:(NSError *)error {
    if (central == _central && p == _device) [self disconnect:@"蓝牙已断开，请重新扫描"];
}

- (void)centralManager:(CBCentralManager *)central didConnectPeripheral:(CBPeripheral *)p {
    if (central == _central && p == _device) [p discoverServices:@[GXUUID(@"BBAA")]];
}

- (void)peripheral:(CBPeripheral *)p didDiscoverServices:(NSError *)error {
    if (p != _device) return;
    for (CBService *service in p.services) {
        if (!error && [service.UUID isEqual:GXUUID(@"BBAA")]) {
            [p discoverCharacteristics:@[GXUUID(@"BB01"), GXUUID(@"BB02")] forService:service];
            return;
        }
    }
    [self disconnect:@"未发现 BBAA 服务，请重新选择设备"];
}

- (void)peripheral:(CBPeripheral *)p didDiscoverCharacteristicsForService:(CBService *)service error:(NSError *)error {
    if (p != _device) return;
    for (CBCharacteristic *c in service.characteristics) {
        if ([c.UUID isEqual:GXUUID(@"BB01")] &&
            (c.properties & (CBCharacteristicPropertyWrite | CBCharacteristicPropertyWriteWithoutResponse))) _write = c;
        if ([c.UUID isEqual:GXUUID(@"BB02")] &&
            (c.properties & (CBCharacteristicPropertyNotify | CBCharacteristicPropertyIndicate))) _notify = c;
    }
    if (error || !_write || !_notify) {
        [self disconnect:@"设备不支持 BB01 写入或 BB02 通知"];
        return;
    }
    [p setNotifyValue:YES forCharacteristic:_notify];
}

- (void)peripheral:(CBPeripheral *)p didUpdateNotificationStateForCharacteristic:(CBCharacteristic *)c error:(NSError *)error {
    if (p != _device || c != _notify) return;
    if (error || !c.isNotifying) {
        [self disconnect:@"通知不可用，请重新扫描"];
        return;
    }
    [_timer invalidate];
    if (_subscribed) return;
    _subscribed = YES;
    if (_credentialsCompletion) {
        [self send:GXReadName value:nil];
        return;
    }
    self.onChange(@"已连接，可以读取或设置 Wi-Fi");
}

- (void)send:(GXWiFiCommand)command value:(NSString *)value {
    if (!self.ready || self.busy) return;
    if (_device.state != CBPeripheralStateConnected || !_notify.isNotifying) {
        [self disconnect:@"蓝牙已断开，请重新扫描"];
        return;
    }
    NSData *data = nil;
    if (command == GXSetChannel) {
        NSInteger channel = value.integerValue;
        if (channel < 1 || channel > 13 || ![value isEqualToString:@(channel).stringValue]) {
            self.onChange(@"信道请输入 1 至 13 的整数");
            return;
        }
        uint8_t byte = (uint8_t)channel;
        data = [NSData dataWithBytes:&byte length:1];
    } else if (command == GXSetName || command == GXSetPassword) {
        data = [value dataUsingEncoding:NSUTF8StringEncoding];
        if (!data.length || data.length > GXMaxPayload || memchr(data.bytes, 0, data.length)) {
            self.onChange(@"名称和密码须为 1 至 26 个 UTF-8 字节，不能包含空字符");
            return;
        }
    }
    uint8_t frame[GXMaxFrame];
    size_t length = GXEncode(frame, ++_sequence, command, data.bytes, data.length);
    _command = command;
    _request = [NSData dataWithBytes:frame length:length];
    _attempt = 0;
    [self startAttempt];
}

- (void)startAttempt {
    _attempt++;
    _received = [NSMutableData data];
    _sent = 0;
    NSString *action = @"等待设备应答";
    if (_credentialsCompletion) {
        action = _command == GXReadName ? @"正在读取 Wi-Fi 名称" : @"正在读取 Wi-Fi 密码";
    }
    self.onChange([NSString stringWithFormat:@"%@（%lu/3）", action, (unsigned long)_attempt]);
    __weak typeof(self) weakSelf = self;
    _timer = [NSTimer scheduledTimerWithTimeInterval:2 repeats:NO block:^(NSTimer *timer) {
        [weakSelf timedOut];
    }];
    [self writeNext];
}

- (void)timedOut {
    if (!_request) return;
    if (_waitingForWrite || _sent < _request.length) {
        [self disconnect:@"蓝牙写入超时，请重新连接"];
    } else if (_attempt < 3) {
        [self startAttempt];
    } else {
        [self finish:@"设备未应答，请重新读取确认"];
    }
}

// 有响应写入逐片等待确认，无响应写入遵守 CoreBluetooth 流控。
- (void)writeNext {
    BOOL ack = (_write.properties & CBCharacteristicPropertyWrite) != 0;
    CBCharacteristicWriteType type = ack ? CBCharacteristicWriteWithResponse : CBCharacteristicWriteWithoutResponse;
    NSUInteger limit = [_device maximumWriteValueLengthForType:type] ?: 20;
    while (_sent < _request.length && !_waitingForWrite) {
        if (!ack && !_device.canSendWriteWithoutResponse) return;
        NSUInteger size = MIN(limit, _request.length - _sent);
        NSData *part = [_request subdataWithRange:NSMakeRange(_sent, size)];
        _sent += size;
        _waitingForWrite = ack;
        [_device writeValue:part forCharacteristic:_write type:type];
    }
    [self checkReply];
}

- (void)peripheralIsReadyToSendWriteWithoutResponse:(CBPeripheral *)p {
    if (p == _device && _request) [self writeNext];
}

- (void)peripheral:(CBPeripheral *)p didWriteValueForCharacteristic:(CBCharacteristic *)c error:(NSError *)error {
    if (p != _device || c != _write || !_waitingForWrite) return;
    _waitingForWrite = NO;
    if (error) [self disconnect:@"写入失败，请重新连接"];
    else [self writeNext];
}

- (void)peripheral:(CBPeripheral *)p didUpdateValueForCharacteristic:(CBCharacteristic *)c error:(NSError *)error {
    if (p != _device || c != _notify || !_request || error || !c.value.length) return;
    [_received appendData:c.value];
    [self checkReply];
}

- (void)checkReply {
    if (_waitingForWrite || _sent < _request.length) return;
    size_t offset;
    size_t length = GXFindReply(_received.bytes, _received.length, _sequence, _command, &offset);
    if (!length) {
        if (offset) [_received replaceBytesInRange:NSMakeRange(0, offset) withBytes:NULL length:0];
        return;
    }
    const uint8_t *data = (const uint8_t *)_received.bytes + offset + 5;
    NSUInteger count = length - 6;
    if (_command < GXReadName) {
        if (count != 1) [self finish:@"设置应答格式错误"];
        else if (data[0]) [self finish:[NSString stringWithFormat:@"设置失败，设备状态 0x%02X", data[0]]];
        else [self finish:@"设置成功，可重新读取确认"];
        return;
    }
    NSString *value = nil;
    if (_command == GXReadChannel) {
        if (count == 1 && data[0] >= 1 && data[0] <= 13) value = @(data[0]).stringValue;
    } else {
        while (count && !data[count - 1]) count--;
        if (!memchr(data, 0, count)) {
            value = [[NSString alloc] initWithBytes:data length:count encoding:NSUTF8StringEncoding];
        }
    }
    if (value && _credentialsCompletion) {
        if (_command == GXReadName && !value.length) {
            [self disconnect:@"设备返回的 Wi-Fi 名称为空，请检查设备设置"];
            return;
        }
        if (_command == GXReadName) {
            _ssid = value;
            [self clearRequest];
            [self send:GXReadPassword value:nil];
        } else {
            GXCredentialsCompletion completion = _credentialsCompletion;
            NSString *ssid = _ssid;
            [self stop];
            completion(ssid, value, nil);
        }
        return;
    }
    if (value) self.onRead(_command, value);
    [self finish:value ? @"读取成功" : @"设备返回的数据格式错误"];
}

- (void)clearRequest {
    [_timer invalidate];
    _request = nil;
    _received = nil;
}

- (void)finish:(NSString *)message {
    if (_credentialsCompletion) {
        [self disconnect:message];
        return;
    }
    [self clearRequest];
    self.onChange(message);
}
@end
