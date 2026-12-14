# CNDT MPC 手机端 Flutter 示例

默认使用电脑 A 与真实手机 B 通过 USB 联调（见下文）。也可以切换到「本机模拟」，在手机或 Mac 上模拟硬件 A 和手机 B，通过随 App 打包的预编译 Rust 库 完成固定 2-of-2 DKG。一次点击按用途独立创建六个临时密钥组。使用测试许可签发方和两个私有目录，执行备份密文写入、读回校验、双方 commit，并分别从各自的活动组公钥编码地址。USB 模式对照电脑终端与手机屏幕，本机模拟模式对照每种配置的两个地址。确认后才显示二维码和复制入口。

**仅用于联调，请勿转入资产。** 仅在「本机模拟」模式下，两个角色共用一块屏幕。页面保留本轮原生端点、临时份额和本端备份。在每张地址卡片点「钱包方法联调」复用该密钥组，点「返回创建页」结束会话并清理。旧版一次性 FFI 仍在调用结束时清理。官方 App 证明、云备份、BLE/二维码设备传输及独立硬件屏幕需要真实产品集成。

## 运行

Flutter 项目使用预编译动态库。将构建方交付的 `native/` 目录复制到项目根目录即可。构建钩子按目标平台、架构和设备类型选择本地文件。Flutter 机器只需 Flutter 及对应平台的常规构建工具。

在 cndt-mpc-core 仓库生成或更新产物后复制（将路径替换为 Flutter 项目位置）：

```sh
./scripts/package-phone-example.sh
rsync -a dist/mpc-phone-example/native/ /path/to/mpc_phone_example/native/
```

```sh
flutter pub get
flutter run -d macos
# 查看已连接的 iOS / Android 设备
flutter devices
flutter run -d <device-id>
```

Android 使用 `native/<target>/libmpc_phone_demo.so`。iOS 真机、iOS 模拟器和 macOS 各自使用对应 target 目录中的 `libmpc_phone_demo.dylib`。Mac 联调脚本启动对应主机目录下的 `hardware-a`，校验文件可在该目录执行 `shasum -a 256 -c SHA256SUMS`。升级时成套替换库和模拟器。

六种配置为 EVM、TRON、BTC P2WPKH、BTC Taproot、Solana 和 Sui。BTC 地址统一为 regtest。Taproot 使用已 tweak 的输出公钥。地址编码在示例原生层，Dart 通过后台 isolate 获取两端公开地址和组公钥。

```sh
flutter analyze
flutter test
```

测试包含六种配置的真实原生调用及手动确认后开放复制的界面测试。

## 生成 Flutter FFI 绑定

在示例根目录运行以下命令。生成器使用本地 libclang（macOS 可使用 Xcode 的工具链）。

```sh
flutter pub get
dart run ffigen --config ffigen.yaml
```

输入为随预编译库交付的 `native/include/cndt_mpc_phone_demo.h`，输出为 `lib/generated/mpc_phone_demo_bindings.dart`。`lib/native_demo.dart` 调用生成的函数。更新 SDK 时一起复制头文件和对应平台的库，再执行生成命令。Flutter 端只需要 Dart/Flutter 和 libclang 即可生成绑定。

## 电脑 A 与真实手机 B（默认模式）

两端使用各自的身份、私有目录、本机封装密钥和恢复凭证。一个配对码和一条 USB 连接覆盖全部六种配置。每种配置分别申请许可并执行双端 DKG、备份校验和提交，状态按配置分目录保存。任一组失败则整次返回错误，不展示部分结果。电脑只显示 A 独立计算的地址，手机只显示 B 的地址；确认一致后，手机才展示二维码。本轮可继续操作任一组。关闭本轮后清理临时份额，重新创建会得到不同的组。

### 在同一密钥组上运行 SDK 方法

每张地址卡的「查看分片信息」会重新校验当前手机分片，并显示持有端、身份公钥、密钥组 ID、分片代次 ID 和 epoch。R1 刷新后密钥组 ID 保持一致，分片代次 ID 更新。默认展示公开描述符。仅在临时钱包调试版中，构建原生包时设置 `CNDT_DEMO_SHARE_VIEW=1`，复制产物和头文件、重新生成 Dart 绑定，再用 `flutter run --debug --dart-define=CNDT_DEMO_SHARE_VIEW=true` 运行。新建测试钱包后从「查看分片信息」进入「查看手机 B 恢复分片明文（仅测试）」。页面以十六进制显示当前代完整 B 端协议包。R1 导入仍需要匹配的原备份密文、凭证和存活端授权。

进入「钱包方法联调」，选操作并点击「执行操作」。USB 模式下保持电脑 A 进程和 USB 连接，电脑和手机各自在本端执行操作。本机模式在不同临时目录运行 A、B。以下操作对六种配置均可用。

| 功能 | 实际调用与结果 |
|---|---|
| 状态、分片校验 | `status`、`validate_share`、`validate_pair`；展示活动状态、epoch 和地址 |
| 密文备份 | `backup` 写入本端临时备份介质，读回后执行 `validate_backup`；单独校验会再次读取已有备份 |
| 签名、验签、对账 | `sign` 为本轮组、代次和请求号绑定的测试消息签名；`verify` 和 `reconcile_sign` 使用上一笔请求。显示实际输入、签名和适用的 recovery ID |
| R1 丢失 A / 丢失 B | 在手机确认演示；替换端使用新身份、独立测试恢复凭证和该端备份，存活端模拟授权。依次运行 `authorize_recovery`、`import_recovery`、`refresh_recovery` 和备份提交。地址及组公钥复核成功后显示新 epoch。可再次签名验证 |
| 诊断 | 查看当前手机端点的最近 SDK INFO 记录，读取后消费；不输出分片或恢复凭证 |

签名输入仅用于本地测试，两端独立构造同一份数据，不广播交易。演示在本端保留独立恢复凭证和密文，模拟替换端取得恢复材料；没有云端保管或真实设备身份审批。操作前置条件错误可修正后重试，传输或协议失败会关闭整轮临时会话。USB 模拟器在等待下一条命令 15 分钟后退出。调试热重启导致原生会话仍被占用时，完整退出并重新启动 App。

交互式接口采用 `cndt_demo_open / cndt_demo_operation / cndt_demo_close`；open 返回会话号和六个公开描述，operation 接收会话号、profile、操作码并返回公开 JSON，close 释放资源。open/operation 输出缓冲区均至少 8192 字节。USB 交互模式使用 CNDTUSB2，旧 CNDTUSB1 客户端继续由新版电脑模拟器支持。

### Android USB

1. 连接已开启 USB 调试的手机，在手机上授权此电脑。通过 `adb devices` 找到设备序列号。
2. 执行 `adb -s SERIAL reverse tcp:31416 tcp:31416`。在示例根目录运行 `./scripts/hardware-a.sh android`，保持终端打开。
3. 在另一个终端运行 `flutter run -d SERIAL`（也可安装调试 APK）。选择 **USB 真机联调**，输入电脑显示的八位配对码，点击 **开始双端 DKG**。
4. 双方激活后，App 自动显示「DKG 钱包地址」，按配置列出手机 B 的六个完整地址。对照电脑 A 的终端输出，逐字核对后可在手机上确认并复制。调试版也会在 Flutter 日志中输出 `DKG_ADDRESS profile=… role=B address=…`。点「返回创建页」可准备下一轮。一轮使用一个配对码、一个硬件 A 进程。下一轮重新运行脚本。结束联调可执行 `adb -s SERIAL reverse --remove tcp:31416`。

### iOS USB

电脑需有 libusbmuxd 的 `iproxy` 工具，iPhone 需信任电脑并安装已签名的 App（例如 `flutter run -d DEVICE_ID`）。先执行 `iproxy 31416:31416`（多个设备时指定 UDID），再在另一终端运行 `./scripts/hardware-a.sh ios`。手机输入配对码并点击开始，**随后在硬件 A 终端按回车**。此方向由电脑主动经 USB 转发连接到手机的回环监听端。其余核对步骤与 Android 相同。

本模式只用于受信任开发机和 USB 调试连接。两端套接字仅使用 127.0.0.1；端口 31416 不应暴露到局域网。八位码用于匹配本次实验，开发用许可由电脑临时签发。生产 BLE/QR 认证加密、官方 App 证明和可恢复的持久化保管需要独立接入。监听端等待连接最多三分钟；失败时重启硬件 A 并使用新的配对码。两端地址不同请停止使用该次结果。

原生维护者在 cndt-mpc-core 运行 `cargo test --locked -p mpc_phone_demo --test usb` 验证六种配置的跨端传输、分片目录归属和错误配对码。运行中的电脑 A 也可以配合 `flutter test -d SERIAL --dart-define=USB_PAIR=八位配对码 integration_test/usb_phone_test.dart`，在真机上自动执行一次五链联调，测试输出 B 的公开地址以便与 A 的终端输出比较。

示例扩展了 USB 和原生入口中的配置选择字节：0 请求固定顺序的全部六组（返回数组），1–6 保留原单组行为。批量调用的 JSON 输出缓冲区至少 4096 字节。手机与电脑脚本均需使用支持批量创建的版本。iPhone 的 USB 步骤尚待真机验证。
