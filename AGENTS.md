# SesameOS3 iOS

iOS Web APP 的原生壳和 Sesame SDK。壳承载 WKWebView，只提供平台能力（BLE、推送、自动解锁、固件升级）和 iOS 专属功能（Siri / App Intents、Watch）；业务规则、页面和文案在 Biz。目录见 README 的「项目结构」，壳与 Bridge 的分工见「职责划分」。

## 改动范围

- 不在壳里复制 Biz 已有的业务逻辑。操作失败时把系统、SDK 给的原因原样传给 Biz，给用户看的句子由 Biz 写。
- Bridge（`SesameApp/SesameApp/Bridge`）的 action 名、参数、返回结构与 Android 一致：新增或修改时，同时确认 `SesameOS3_Android` 和 Biz 的 `src/services/appBridge.js`。
- Biz 发布即生效，壳要等用户更新：改 Bridge 时，新 Biz 配旧壳、旧 Biz 配新壳都要能用。
- OS2（`Sources/SesameSDK/Ble/SesameOS2`：Sesame 3 / 4、Bot 1、Bike 1）和 WiFi Module 2：只修已发现的 bug，不新增功能。
- 新增产品见 README 的「维护约定」。

## 约定

- amplify-swift 锁定 Exact 2.58.3（工程的包引用和 `SesameApp/SesameGateway/Package.swift`），不放宽：更高版本带入的 aws-sdk-swift 1.7 构建插件，在 iOS 与内嵌的 watchOS 一起编译时报 "Multiple commands produce"。
- `Date` 不用 `>=` / `<=` 比较，用 `<`、`>` 或 `timeIntervalSince`：Xcode 27.2 的 SDK 下这两个运算符在 iOS 27.2 上会崩溃。
- `Package.resolved` 被 Xcode 改回旧版本时不要提交：它的 `originHash` 含本机路径，各人机器上不一致。在本机执行 `defaults write com.apple.dt.Xcode IDEPackageOnlyUseVersionsFromResolvedFile -bool YES` 后重开 Xcode 即可。
- `SesameApp/Config/App.xcconfig` 里的页面地址和 `SESAME_DEV_MAC_IP` 是各人本机的调试配置，改动不提交。
- 本仓库推送 master 后同步到公开仓库：新增含密钥或内部配置的文件时，同一提交中在 `.github/workflows/sync-to-public.yml` 加排除规则。
- 改动让 README 的内容不再成立时，同一次改动里更新，日、中、英三个版本一起改。

## 验证

- 用 Xcode 编译，在模拟器上 Run，实际操作改到的功能；页面来自本机 Biz，配置见 README 的「内部开发」。
- 模拟器没有蓝牙、相机、NFC、推送：这些能力的改动要在真机上确认。
- 原生自绘的文案（权限弹窗、通知、Siri / App Intents、Watch）有改动时，`ja`、`en`、`zh-Hans`、`zh-Hant` 四种语言都看。
