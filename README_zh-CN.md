![Sesame SDK](https://raw.githubusercontent.com/CANDY-HOUSE/.github/refs/heads/main/profile/images/SesameSDK.png)

# SesameOS3 iOS

[日本語](README.md) | 简体中文 | [English](README_en.md)

iOS Web App 宿主与 Swift Sesame SDK 开源项目。页面、账号与云端业务由 [Biz3](https://github.com/CANDY-HOUSE/biz.candyhouse.co) 负责，WebView、蓝牙与系统能力由 iOS 负责（与 Android Web App 架构相同）。

**Biz 负责业务逻辑，iOS 负责原生能力，Bridge 负责通信。**

```mermaid
flowchart LR
  Biz[Biz3 React UI / Business] <-->|WKScriptMessageHandler| App[SesameApp iOS]
  App --> SDK[SesameSDK BLE]
  SDK <--> Device[SESAME]
  Biz <-->|WebSocket| AWS[Cloud services]
```

> iOS 专属功能：Siri／快捷指令（App Intents，兼容旧短语）、Apple Watch（`SesameWatch`）。二者不经 WebView，蓝牙不可用时经 `SesameGateway` 走网关。

- [CANDY HOUSE 官网](https://jp.candyhouse.co/)
- [App Store](https://apps.apple.com/app/id1532692301/)
- [TestFlight](https://testflight.apple.com/join/Rok4GOFD/)

运行 App 需要 [Biz](https://github.com/CANDY-HOUSE/biz.candyhouse.co)（App 启动时加载该页面）。

## 接入 SDK

### 开发环境

- Xcode 15 或更高版本（打开 `SesameApp.xcodeproj` 需要 Xcode 16 或更高版本）
- Swift 5.9 或更高版本
- iOS 16 或更高版本 / watchOS 9 或更高版本

### 1. 通过 Swift Package Manager 添加依赖

在 Xcode 中选择 **File > Add Package Dependencies...**，添加以下地址：

```text
https://github.com/CANDY-HOUSE/SesameSDK_iOS_with_DemoApp.git
```

通过 `Package.swift` 添加时，请将 `<version>` 替换为 [Tags](https://github.com/CANDY-HOUSE/SesameSDK_iOS_with_DemoApp/tags) 中需要使用的版本标签：

```swift
dependencies: [
    .package(
        url: "https://github.com/CANDY-HOUSE/SesameSDK_iOS_with_DemoApp.git",
        from: "<version>"
    )
]
```

为需要使用 SDK 的 Target 添加 `SesameSDK`，然后在 Swift 文件中导入：

```swift
import SesameSDK
```

### 2. 配置蓝牙权限

在应用的 `Info.plist` 中添加蓝牙用途说明。如需在后台保持 BLE 连接，还应在 Background Modes 中启用 `bluetooth-central`。

```xml
<key>NSBluetoothAlwaysUsageDescription</key>
<string>使用蓝牙连接 Sesame 设备。</string>
<key>NSBluetoothPeripheralUsageDescription</key>
<string>使用蓝牙与 Sesame 设备通信。</string>
```

### 3. 初始化

启动时初始化 `CHBleSupport`。`host` 是提供注册、受限钥匙签名、历史与电量上传的 `CHBleHost`，`keys` 是负责保存和删除钥匙的 `CHKeyPersistence` 实现。`gatewayTenantId` 是 WM2 连接 Wi-Fi 时写入的网关租户标识。SDK 不指定后端通信方式和存储方式，接口见 [CHBleSupport.swift](Sources/SesameSDK/Ble/CHBleSupport.swift)。

```swift
CHBleSupport.initialize(host: backend, keys: keyStore, gatewayTenantId: gatewayTenantId)
```

SDK 自身不连接云端，需要后端参与的环节都通过 `CHBleHost` 交给应用。SesameApp 的 `BleBackend` 把它们经 Bridge 转给 Biz，这是本 App 的做法，不是 SDK 的要求。只通过蓝牙使用 OS3 设备时不需要服务器，可按下例实现：

```swift
final class Backend: CHBleHost {
    func isNetworkAvailable() -> Bool { true }
    func shouldUploadHistory(deviceId: UUID) -> Bool { false }

    func registerOs3(deviceId: UUID, productType: Int, publicKey: String, result: @escaping CHResult<CHEmpty>) {
        result(.success(CHResultStateNetworks(input: CHEmpty())))
    }

    func signGuestKey(deviceId: UUID, token: String, secretKey: String, result: @escaping CHResult<String>) {
        result(.failure(CocoaError(.featureUnsupported)))
    }

    func postHistory(deviceId: UUID, historyHex: String, os3: Bool, result: @escaping CHResult<CHEmpty>) {
        result(.success(CHResultStateNetworks(input: CHEmpty())))
    }

    func postBatteryData(deviceId: UUID, payload: String, result: @escaping CHResult<Int>) {
        result(.failure(CocoaError(.featureUnsupported)))
    }

    func postFirmwareVersion(deviceId: UUID, versionTag: String, result: @escaping CHResult<CHEmpty>) {
        result(.success(CHResultStateNetworks(input: CHEmpty())))
    }

    func registerOs2(deviceId: UUID, appKey: String, nonce: String, registrationKey: String, productType: String, result: @escaping CHResult<CHRegistrationResult>) {
        result(.failure(CocoaError(.featureUnsupported)))
    }
}
```

| 方法 | 用途 | 没有后端时 |
| --- | --- | --- |
| `isNetworkAvailable` | 受限钥匙登录、历史上传前判断网络是否可用 | 返回 `true` |
| `registerOs3` | OS3 设备注册前通知后端，回调成功后才继续注册。钥匙由 App 与设备在本地协商，不依赖后端返回的内容 | 回调成功 |
| `signGuestKey` | 用受限钥匙（`secretKey` 以 16 个 `0` 开头）登录时调用。后端以设备的真实钥匙对 `token` 计算 AES-CMAC，返回十六进制字符串 | 回调失败；不使用受限钥匙时不会被调用 |
| `shouldUploadHistory`、`postHistory` | 前者返回 `true` 时，读到的历史交给 `postHistory`；回调成功后 SDK 才从设备删除该条 | `shouldUploadHistory` 返回 `false` |
| `postBatteryData` | 设备上报电量数据时调用。回调的百分比通过 `onBatteryPercentageChanged` 通知 | 回调失败 |
| `postFirmwareVersion` | 读取到固件版本后上报 | 回调成功 |
| `registerOs2` | OS2 设备注册，需要服务器签名（OS2 只修复已发现的问题，不新增功能） | 回调失败 |

### 4. 发现并注册设备

```swift
final class DeviceScanner: CHBleManagerDelegate, CHDeviceStatusDelegate {
    private var target: CHDevice?

    func start() {
        CHBluetoothCenter.shared.delegate = self
        CHBluetoothCenter.shared.enableScan { _ in }
    }

    func didDiscoverUnRegisteredCHDevices(_ devices: [CHDevice]) {
        guard let device = devices.first else { return }
        target = device
        device.delegate = self
        if device.deviceStatus == .receivedBle() {
            device.connect { _ in }
        }
    }

    func onBleDeviceStatusChanged(
        device: CHDevice,
        status: CHDeviceStatus,
        shadowStatus: CHDeviceStatus?
    ) {
        guard status == .readyToRegister(), device.deviceId == target?.deviceId else { return }
        device.register { result in
            if case .failure(let error) = result {
                print(error.localizedDescription)
            }
        }
    }
}
```

注册完成后，生成的钥匙交给 `CHKeyPersistence.save`。已保存的钥匙（下例中的 `savedKey`）用 `restoreDevice` 恢复，BLE 登录后即可操作：

```swift
if let device = CHBluetoothCenter.shared.restoreDevice(savedKey) {
    device.delegate = statusDelegate
    device.connect { _ in }
    // After BLE login, for a CHSesame5-compatible device:
    (device as? CHSesame5)?.toggle(historytag: historyTag) { _ in }
}
```

## 项目结构

| 路径 | 说明 |
| --- | --- |
| `Package.swift` | 定义 `SesameSDK` 与 `AESc` 的 Swift Package |
| `Sources/SesameSDK` | BLE、OS2/OS3 设备实现、宿主契约（`CHBleSupport`） |
| `Sources/SesameSDK/Ble/SesameOS3` | 当前维护的 OS3 实现 |
| `SesameApp/SesameApp` | iOS App：WKWebView 宿主（`App`）、Bridge（`Bridge`）、BLE 与设置（`Ble`）、钥匙与旧数据（`Data`）、推送（`Push`）、自动解锁（`AutoUnlock`）、外部网页与启动遮罩（`UI`） |
| `SesameApp/NotificationService` | 推送图片附件的 Notification Service 扩展 |
| `SesameApp/SesameWatch` | Apple Watch App |
| `SesameApp/SesameWatchWidget` | Apple Watch 表盘小组件 |
| `SesameApp/SesameApp/Gateway` | Siri、Watch 使用的网关 REST 客户端（两个 target 共用） |
| `SesameApp/Config` | Biz 页面域名（xcconfig） |

## OS3 设备架构

```mermaid
flowchart TB
    Device[CHDevice]

    Device --> Lock[CHSesameLock]
    Lock --> LockBase[CHSesameOS3LockBase]
    LockBase --> S5[CHSesame5Device]
    LockBase --> Bike2[CHSesameBike2Device]
    Bike2 --> Bike3[CHSesameBike3Device<br/>+ Fingerprint capability]
    LockBase --> Bot2[CHSesameBot2Device]

    Device --> Connector[CHSesameConnector]
    Connector --> Bio[CHSesameBiometricDevice]
    Bio --> BioImpl[CHSesameBiometricDeviceImpl<br/>Capabilities by product profile]

    Device --> Hub[CHHub3 / CHHub3Device]
```

### 当前维护产品

产品范围以 `CHProductModel` 为准，并按实际 Device 实现分组：

| Device 实现 | 产品 |
| --- | --- |
| `CHSesame5Device` | Sesame 5、Sesame 5 Pro、Sesame 5 US、Sesame 6、Sesame 6 Pro、Sesame 6 Pro SlidingDoor、Sesame miwa、BLE Connector 1 |
| `CHSesameBike2Device` | Sesame Bike 2 |
| `CHSesameBike3Device` | Sesame Bike 3（指纹能力） |
| `CHSesameBot2Device` | Sesame Bot 2、Sesame Bot 3 |
| `CHSesameBiometricDeviceImpl` | Open Sensor 1/2、Remote、Remote Nano、Sesame Touch 1/1 Pro/2/2 Pro、Sesame Face 1/1 Pro/1 AI/1 Pro AI/2/2 Pro/2 AI/2 Pro AI/3 |
| `CHHub3Device` | Hub 3、Hub 3 Pro |

> 只修复已发现的问题、不新增功能：Sesame 3（`sesame2`）、WiFi Module 2（`wifiModule2`）、Sesame Bot 1（`sesameBot`）、Sesame Bike 1（`bikeLock`）、Sesame 4（`sesame4`）。SesameOS2 实现同样如此。

### 生物识别能力

`CHSesameBiometricDeviceImpl` 根据产品 Profile 组合 Capability：

| 产品系列 | Capability |
| --- | --- |
| Touch | 卡片、指纹 |
| Touch Pro | 卡片、指纹、密码 |
| Face | 卡片、指纹、掌纹、人脸 |
| Face Pro | 卡片、指纹、密码、掌纹、人脸 |
| Face AI | 掌纹、人脸 |
| Face Pro AI | 密码、掌纹、人脸 |

相关 API：`CHCardCapable`、`CHFingerPrintCapable`、`CHPassCodeCapable`、`CHPalmCapable`、`CHFaceCapable` 与 `CHRemoteNanoCapable`。

## 维护约定

- 新产品需先在 `CHProductModel` 中登记，并映射到对应的 OS3 Device 实现。
- 共性行为优先收敛到基础类；产品差异通过独立实现或 Capability 组合完成。
- `Sources/SesameSDK/Ble/SesameOS2` 为历史兼容代码：只修复已发现的问题，不新增功能。

## 内部开发

Biz 页面域名由 `SesameApp/Config/App.xcconfig` 中的 `SESAME_WEB_HOST` 指定，写入 Info.plist 的 `SesameWebHost` 与 `WKAppBoundDomains`。Release 为 `biz.candyhouse.co`（HTTPS）。Debug 由开发者自行设置为 `localhost`（本地 Biz 开发服务器 `http://localhost:3000`）或预发环境域名（HTTPS）。真机上的 `localhost` 是手机自身：真机连本地时，把 `SESAME_DEV_MAC_IP` 填为 Mac 的局域网 IP。App（仅 Debug）会在手机的 `localhost:3000` 上监听并转发到 Mac 的 `IP:3000`（类似 `adb reverse`），页面地址仍是 `http://localhost:3000`。首次运行需允许“本地网络”权限，手机与 Mac 需在同一局域网。模拟器和预发域名保持 `SESAME_DEV_MAC_IP` 为空。改动不要提交。

不修改 Biz 时，把 Debug 的 `SESAME_WEB_HOST` 设为 `biz.candyhouse.co` 即加载正式环境的 Biz，无需启动 Biz。

需要修改 Biz 时，用 `git clone https://github.com/CANDY-HOUSE/biz.candyhouse.co.git Biz3` 克隆到与本仓库同级的目录，再从上级目录在两个终端中分别运行；保持 Biz 开发服务运行：

```bash
# Terminal 1: Biz3
cd Biz3
nvm use
yarn install --frozen-lockfile
yarn dev
```

```bash
# Terminal 2: iOS（也可以用 Xcode 打开 SesameApp.xcodeproj 运行）
cd <本仓库>/SesameApp
xcodebuild -project SesameApp.xcodeproj -scheme SesameApp -destination 'platform=iOS Simulator,name=iPhone 18 Pro' build
```

Siri、Watch 与 WiFi Module 2 用到的网关配置为 `SesameApp/SesameApp/Resources/sesamegateway.json`。公开仓库里的是公开版文件，其中 `gatewayTenantId` 是占位值，使用 WiFi Module 2 时换成自己的值。

Bundle ID `co.candyhouse.sesame2`、App Group `group.candyhouse.widget`、Keychain 共享组与旧原生版相同，覆盖安装后保留旧数据。

## 职责划分

Biz 实现业务规则、状态管理、页面交互与云端请求；iOS 提供 WKWebView、BLE、权限、持久化与系统能力；Bridge 负责可信来源校验以及请求、响应、事件的通信，不包含业务逻辑。

```mermaid
flowchart TB
  VC[SesameViewController lifecycle] --> Bridge[WebViewBridge trusted origin]
  VC --> Cover[StartupCover / ExternalPage / edge back]
  Bridge --> Handler[NativeRequestHandler]
  Handler --> BLE[BleController / Registration / Settings]
  Handler --> Platform[Push / AutoUnlock / Firmware DFU]
  BLE --> Backend[BleBackend]
  Backend --> Biz[Biz cloudRequest]
```

- 页面 → 原生：`webkit.messageHandlers.sesameNative`，只接受主框架、且协议、主机、端口与 `SesameWebOrigin` 完全一致的消息。
- 原生 → 页面：`__sesameNativeReceive`。消息格式（`{action, requestId, ...}`、`{type, data}`）与 action 名称与 Android 相同。
- 主文档切换时 Bridge 递增代次，丢弃未完成的请求和迟到的回复。
- 外部网页在不接 Bridge 的独立 WKWebView 中打开，http、mailto、tel 交给系统；摄像头、麦克风只授权给可信来源。
- Universal Links 和应用内浏览器共用 `https://biz.candyhouse.co/assistant#<交接码>`。iOS 只接受 64 位小写十六进制交接码，等 Biz 就绪后通过与推送共用的 `navigate` 事件传递路径。Biz 负责验证账号和恢复对话。Universal Links 需要在 Biz 的 `apple-app-site-association` 文件中登记应用 ID 和 `/assistant` 路径。
- iOS 没有返回键：从左边缘滑动时向 Biz 发送 `back`（根 Tab 页不处理）。

钥匙保存在 Keychain（`AfterFirstUnlockThisDeviceOnly`，共享组），不放在 WebView 存储中。旧原生版 `CHDeviceModel.sqlite` 中的钥匙首次启动时迁入 Keychain，逐条读回确认后才删除旧文件。`home.deviceKey` 只返回当前可见或待上传的钥匙。

旧原生版的登录不衔接，需重新登录，本机钥匙由 KeyHandoff 同步。
