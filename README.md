# ChargeLeaf / 小满充电

ChargeLeaf is a macOS menu bar app for charge limits and live battery power flow. Its Chinese name is 小满充电.

The project is experimental and hardware-specific. It was tested on an Apple silicon MacBook Air with Mac15,12, macOS 15.8.2, and firmware `mBoot-20457.41.3`. The app checks the device and firmware at runtime and falls back to read-only status when the control profile is not recognized.

## 中文

### 简介

小满充电是一款 macOS 菜单栏应用，用于设置日常充电上限，并显示适配器、电脑和电池的实时功率。

当前版本针对 Apple 芯片 MacBook 的一组固件接口开发。充电控制接口属于未公开的系统接口，系统更新或固件更新可能改变行为。

### 功能

- 日常充电上限 80%、85%、90%、95% 和 100%
- 一键临时充满到 100%
- 拔下电源后恢复临时充满前的日常上限
- 菜单栏状态颜色
  - 红色表示电池放电
  - 黄色表示电池充电
  - 绿色表示交流电供电且电池功率接近零
  - 灰色表示数据不足或状态尚未确认
- 菜单栏显示最近一次供电状态和功率读数
- 支持深色模式和登录时打开
- 读取功率时不需要管理员权限

### 兼容性

已验证的硬件组合如下。

- Apple silicon MacBook Air
- Mac15,12
- macOS 15.8.2
- 固件 `mBoot-20457.41.3`

源码中的兼容性检查允许 Mac15,12 和 Mac15,13，并要求 macOS 15 系列的 Darwin 24 和 `mBoot-20457.*` 固件。其他设备可能进入只读模式。

### 使用

解压发布包后，把 `小满充电.app` 放到个人的“应用程序”文件夹并打开。

在菜单栏点按叶子图标，可以选择日常充电上限。第一次修改上限时，macOS 会请求管理员授权。应用不会保存密码，也不会安装系统级常驻服务。

选择低于 100% 的日常上限后，接入电源并点按“立即充满”，可以临时解除上限。按住 Option 点按菜单栏图标也可以执行这个操作。拔下电源、点按“恢复”或退出应用时，应用会尝试恢复原来的日常上限。

菜单栏图标和面板约每两秒刷新一次。打开面板时会更快刷新。供电面板显示以下读数。

- 适配器输入功率来自 `PDTR`
- 电脑功耗来自 `PSTR`
- 电池功率由 `B0AC` 的有符号电流和 `B0AV` 的电压计算

电池功率为正表示充电，为负表示放电。只有接入电源、系统未报告充电、实时读数完整且适配器输入与电脑功耗大致相符时，应用才会显示“交流电直供”。这个判断代表当前采样，不能保证电池长期保持固定电量或没有自然老化。

### 构建

需要 Apple silicon Mac、Xcode 和 Python 3。请在已登录的普通用户终端中运行，不要使用 `sudo`。

```sh
./build.sh
```

构建脚本会在临时目录生成并校验应用，输出文件为 `dist/小满充电.zip`。应用使用本地临时签名，未经过 Apple 公证。首次打开时，macOS 可能要求在“隐私与安全性”中允许打开。

生成界面预览可以运行以下命令。

```sh
./build.sh preview
```

### 测试

```sh
./test.sh
```

测试覆盖充电上限策略、临时充满、断开电源、手动取消、退出恢复、本地通信、读回校验、写入失败和功率状态判断。测试中的控制器使用模拟对象。功率测试只读当前机器传感器，不修改充电设置。

只读状态命令如下。

```sh
~/Applications/小满充电.app/Contents/MacOS/ChargeLeaf --status
```

输出中的 `read=0` 表示读取成功。`limit=100 resume=0` 表示当前没有启用小满的充电上限。

### 控制方式和限制

- 菜单栏应用只读硬件
- 需要修改上限时，应用通过 macOS 管理员授权启动受限控制程序
- 控制程序会检查机型、系统、固件、字段类型、长度和属性
- 每个固件字段写入后都会读回验证
- 充电上限使用 `bfF0`、`bfD0` 和 `bfE0`
- 恢复充电的阈值默认比上限低 5 个百分点
- 应用不会主动断开适配器、强制放电或修改温度保护
- 休眠期间发生拔插时，应用可能要等到唤醒后才能更新状态
- 不建议和其他充电管理工具同时运行

降低上限不会主动把当前电量放电到上限。温度、电源适配器、系统电池健康管理和固件策略都可能影响实际充电行为。

移除前请先选择 100%，确认面板显示“跟随系统”，关闭“登录时打开”，退出应用后再移除。

## English

### Overview

ChargeLeaf is a macOS menu bar app that manages a daily charge limit and shows live power flow for the adapter, the computer, and the battery.

The project is experimental and hardware-specific. It was tested on an Apple silicon MacBook Air with Mac15,12, macOS 15.8.2, and firmware `mBoot-20457.41.3`. The app probes the device and firmware at runtime and uses read-only status when the control profile is not recognized.

### Features

- Daily charge limits of 80%, 85%, 90%, 95%, and 100%
- One-click temporary charging to 100%
- Automatic restoration of the previous daily limit after the adapter is unplugged
- Color-coded menu bar status
  - Red means the battery is discharging
  - Yellow means the battery is charging
  - Green means AC power is supplying the computer while battery power is near zero
  - Gray means the data is incomplete or the state is not confirmed
- Recent power state and wattage in the menu bar tooltip
- Dark Mode and launch-at-login support
- No administrator permission is required for power telemetry

### Compatibility

The verified hardware profile is as follows.

- Apple silicon MacBook Air
- Mac15,12
- macOS 15.8.2
- Firmware `mBoot-20457.41.3`

The runtime gate in the source accepts Mac15,12 and Mac15,13 on Darwin 24 with `mBoot-20457.*` firmware. Other devices may fall back to read-only mode.

### Usage

Extract the release archive and move `小满充电.app` into your personal Applications folder.

Click the leaf icon in the menu bar to choose a daily charge limit. macOS asks for administrator authorization the first time a limit is changed. The app does not store the password and does not install a system-wide resident service.

Choose a daily limit below 100%, connect the adapter, and click “立即充满” to temporarily allow charging to 100%. Holding Option while clicking the menu bar icon performs the same action. Unplugging the adapter, clicking “恢复”, or quitting the app attempts to restore the previous daily limit.

The menu bar icon and panel refresh about every two seconds. The panel refreshes more often while it is open. Its power readings use the following sources.

- Adapter input power comes from `PDTR`
- Computer load comes from `PSTR`
- Battery power is calculated from the signed current in `B0AC` and voltage in `B0AV`

Positive battery power means charging. Negative battery power means discharging. ChargeLeaf reports “AC direct power” only when an adapter is connected, macOS is not reporting battery charging, all live readings are available, and adapter input is reasonably close to computer load. This is a current-sample estimate. It cannot guarantee a fixed battery percentage or zero chemical aging over time.

### Build

You need an Apple silicon Mac, Xcode, and Python 3. Run the commands as the logged-in user. Do not use `sudo`.

```sh
./build.sh
```

The build script creates and verifies the app in a temporary directory. It writes `dist/小满充电.zip`. The app uses a local ad-hoc signature and is not notarized by Apple. macOS may ask you to approve the app under Privacy & Security on first launch.

Generate interface previews with the following command.

```sh
./build.sh preview
```

### Tests

```sh
./test.sh
```

The test suite covers charge-limit policy, temporary full charging, adapter removal, manual cancellation, quit recovery, local IPC, read-back verification, write failures, and power-state inference. Control tests use simulated devices. Power tests only read the current machine sensors and do not change charging settings.

Use the following read-only status command.

```sh
~/Applications/小满充电.app/Contents/MacOS/ChargeLeaf --status
```

`read=0` means the status read succeeded. `limit=100 resume=0` means ChargeLeaf has no active charge limit.

### Implementation and limitations

- The menu bar app only reads the hardware
- Changing a limit starts a restricted control process through macOS administrator authorization
- The control process validates the model, OS, firmware, field types, sizes, and attributes
- Every firmware write is followed by read-back verification
- Charge limits use `bfF0`, `bfD0`, and `bfE0`
- The default resume threshold is five percentage points below the upper limit
- The app does not cut adapter power, force discharge, or change temperature protection
- Adapter changes that happen during sleep may be observed after wake
- Running multiple battery management tools at the same time is not recommended

Lowering the limit does not actively discharge the current battery level to the limit. Temperature, adapter capacity, macOS battery health management, and firmware policy can affect charging behavior.

Before removing the app, select 100%, confirm that the panel shows “跟随系统”, disable launch at login, quit the app, and then remove it.

## References

- [Apple battery health management for Mac](https://support.apple.com/zh-cn/102589)
- [Apple charge limit support](https://support.apple.com/zh-cn/102338)
- [Apple Service Management](https://developer.apple.com/documentation/servicemanagement/smappservice)
- [Apple silicon power readings](https://github.com/dylansantwani/powerflow)
- [PDTR and PSTR power sources](https://github.com/fourlexboehm/wattson)
- [BatteryControl M3 firmware profile](https://github.com/Ednk-1312/BatteryControl#compatibility)

## License

ChargeLeaf is released under the [MIT License](LICENSE).

小满充电使用 MIT 协议开源，详见 [LICENSE](LICENSE)。
