#import "GXBLESettingsViewController.h"
#import "GXBLEWiFiClient.h"

@implementation GXBLESettingsViewController {
    GXBLEWiFiClient *_client;
    NSArray<NSString *> *_titles;
    NSMutableArray<NSString *> *_values;
    NSString *_selected;
    NSString *_status;
    BOOL _showPassword;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"蓝牙 Wi-Fi 设置";
    self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:@"完成"
        style:UIBarButtonItemStyleDone target:self action:@selector(closePage)];
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:@"重新扫描"
        style:UIBarButtonItemStylePlain target:self action:@selector(scan)];
    _titles = @[@"Wi-Fi 名称", @"Wi-Fi 密码", @"Wi-Fi 信道"];
    _client = [GXBLEWiFiClient new];
    __weak typeof(self) weakSelf = self;
    _client.onRead = ^(GXWiFiCommand command, NSString *value) {
        [weakSelf updateValue:value row:command - GXReadName];
    };
    _client.onChange = ^(NSString *message) {
        [weakSelf refresh:message];
    };
    [self scan];
}

- (void)closePage {
    [_client stop];
    [self dismissViewControllerAnimated:YES completion:nil];
}

- (void)scan {
    _selected = nil;
    [_client scan];
}

- (void)updateValue:(NSString *)value row:(NSUInteger)row {
    _values[row] = value;
    if (row == 1) _showPassword = NO;
}

- (void)refresh:(NSString *)message {
    _status = message;
    if (!_client.ready) {
        _values = [@[@"", @"", @""] mutableCopy];
        _showPassword = NO;
        if (!_client.devices.count) _selected = nil;
    }
    self.navigationItem.rightBarButtonItem.enabled = !_client.busy;
    [self.tableView reloadData];
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    return _selected ? [NSString stringWithFormat:@"%@  ·  %@", _selected, _status] : _status;
}

- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section {
    if (!_client.ready) return @"请选择自己的设备，连接后将验证 BK7252N 蓝牙服务。";
    return @"修改名称或密码后，可能需要在系统 Wi-Fi 设置中手动连接设备。";
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    if (_client.ready) return 3;
    return _selected ? 0 : (NSInteger)_client.devices.count;
}

- (UIButton *)button:(NSString *)title action:(SEL)action row:(NSInteger)row {
    UIButton *button = [UIButton buttonWithType:UIButtonTypeSystem];
    [button setTitle:title forState:UIControlStateNormal];
    button.tag = row;
    button.enabled = !_client.busy;
    [button addTarget:self action:action forControlEvents:UIControlEventTouchUpInside];
    return button;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    UITableViewCell *cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:nil];
    NSInteger row = indexPath.row;
    if (!_client.ready) {
        cell.textLabel.text = _client.devices[row];
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        return cell;
    }
    cell.selectionStyle = UITableViewCellSelectionStyleNone;
    cell.textLabel.text = _titles[row];
    NSString *value = _values[row];
    cell.detailTextLabel.text = value.length ? value : @"—";
    cell.detailTextLabel.numberOfLines = 0;
    UIStackView *actions = [UIStackView new];
    if (row == 1 && value.length) {
        if (!_showPassword) cell.detailTextLabel.text = @"••••••••";
        [actions addArrangedSubview:[self button:_showPassword ? @"隐藏" : @"显示" action:@selector(togglePassword) row:row]];
    }
    [actions addArrangedSubview:[self button:@"读取" action:@selector(read:) row:row]];
    [actions addArrangedSubview:[self button:@"设置" action:@selector(editValue:) row:row]];
    actions.distribution = UIStackViewDistributionFillEqually;
    actions.frame = CGRectMake(0, 0, 56 * actions.arrangedSubviews.count, 44);
    cell.accessoryView = actions;
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    if (_client.ready || _selected || indexPath.row >= (NSInteger)_client.devices.count) return;
    _selected = _client.devices[indexPath.row];
    [_client connectAtIndex:indexPath.row];
}

- (void)togglePassword {
    _showPassword = !_showPassword;
    [self.tableView reloadData];
}

- (void)read:(UIButton *)button {
    [_client send:(GXWiFiCommand)(GXReadName + button.tag) value:nil];
}

- (void)editValue:(UIButton *)button {
    NSInteger row = button.tag;
    NSString *hint = row == 2 ? @"请输入 1 至 13 的整数" : @"请输入 1 至 26 个 UTF-8 字节";
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:[@"设置" stringByAppendingString:_titles[row]]
        message:hint preferredStyle:UIAlertControllerStyleAlert];
    [alert addTextFieldWithConfigurationHandler:^(UITextField *field) {
        field.secureTextEntry = row == 1;
        field.autocorrectionType = UITextAutocorrectionTypeNo;
        field.autocapitalizationType = UITextAutocapitalizationTypeNone;
        field.smartQuotesType = UITextSmartQuotesTypeNo;
        field.smartDashesType = UITextSmartDashesTypeNo;
        if (row == 2) field.keyboardType = UIKeyboardTypeNumberPad;
        field.text = self->_values[row];
    }];
    UITextField *input = alert.textFields.firstObject;
    [alert addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    __weak typeof(self) weakSelf = self;
    [alert addAction:[UIAlertAction actionWithTitle:@"写入设备" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
        GXBLESettingsViewController *page = weakSelf;
        if (!page || !page->_client.ready) return;
        // 不把未确认的输入当作设备读值。
        [page updateValue:@"" row:row];
        [page->_client send:(GXWiFiCommand)(GXSetName + row) value:input.text];
    }]];
    [self presentViewController:alert animated:YES completion:nil];
}
@end
