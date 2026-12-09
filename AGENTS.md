# SesameOS3 iOS

iOS Web APP 的原生壳和 Sesame SDK。壳承载 WKWebView，只提供平台能力（BLE、推送、自动解锁、固件升级）和 iOS 专属功能（Siri / App Intents、Watch）；业务规则、页面和文案在 Biz。目录见 README 的「项目结构」，壳与 Bridge 的分工见「职责划分」。

## 中心思想（来自 CEO Jerming）

1. **以项目架构师的全局视角去实作去改。** 不要东一块补丁西一块补丁。先看懂整体，找到问题的根，在根上改一次。
2. **亲眼做全量测试。** Mac 上的 Chrome、iOS 模拟器上的 APP 和 Safari、Android 真机上的 APP 和 Chrome、浅色与深色模式、多语言，都要测到。没看过的不能说「没问题」；没测到的范围要明讲。
3. **Apple, Inc. 风格。** 简洁、一致、留白充足。代码也一样：越少越好。
4. 同一件事只留一套写法。不要 workaround，不要备份文件，不要留下没人用的代码。
5. 没确认的事不要瞎说瞎猜，给我确认清楚。
6. 影响到的每个页面都要测，不是抽样。
7. 汇报时分清楚：哪些是量测过的，哪些是亲眼看过的，哪些没测。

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
