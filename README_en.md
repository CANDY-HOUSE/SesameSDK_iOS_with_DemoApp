![Sesame SDK](https://raw.githubusercontent.com/CANDY-HOUSE/.github/refs/heads/main/profile/images/SesameSDK.png)

# SesameOS3 iOS

[日本語](README.md) | [简体中文](README_zh-CN.md) | English

An open-source project containing the iOS Web App host and the Swift-based Sesame SDK. Pages, accounts and cloud business logic live in [Biz3](https://github.com/CANDY-HOUSE/biz.candyhouse.co); the WebView, Bluetooth and OS features live in iOS (the same architecture as the Android Web App).

**Biz owns business logic, iOS owns native capabilities, and the Bridge owns communication.**

```mermaid
flowchart LR
  Biz[Biz3 React UI / Business] <-->|WKScriptMessageHandler| App[SesameApp iOS]
  App --> SDK[SesameSDK BLE]
  SDK <--> Device[SESAME]
  Biz <-->|WebSocket| AWS[Cloud services]
```

> iOS-only features: Siri and Shortcuts (App Intents, legacy phrases still work) and Apple Watch (`SesameWatch`). Both run without the WebView and fall back to the gateway through `SesameGateway` when Bluetooth is unavailable.

- [CANDY HOUSE official website](https://jp.candyhouse.co/)
- [App Store](https://apps.apple.com/app/id1532692301/)
- [TestFlight](https://testflight.apple.com/join/Rok4GOFD/)

Running the app requires [Biz](https://github.com/CANDY-HOUSE/biz.candyhouse.co) (the app loads this page at startup).

## Integrating the SDK

### Requirements

- Xcode 15 or later (Xcode 16 or later to open `SesameApp.xcodeproj`)
- Swift 5.9 or later
- iOS 16 or later / watchOS 9 or later

### 1. Add the Swift package

In Xcode, select **File > Add Package Dependencies...** and enter:

```text
https://github.com/CANDY-HOUSE/SesameSDK_iOS_with_DemoApp.git
```

When using `Package.swift`, replace `<version>` with the desired version tag from [Tags](https://github.com/CANDY-HOUSE/SesameSDK_iOS_with_DemoApp/tags):

```swift
dependencies: [
    .package(
        url: "https://github.com/CANDY-HOUSE/SesameSDK_iOS_with_DemoApp.git",
        from: "<version>"
    )
]
```

Add `SesameSDK` to the required target, then import it in Swift:

```swift
import SesameSDK
```

### 2. Configure Bluetooth access

Add a Bluetooth usage description to the app's `Info.plist`. To maintain BLE connections in the background, also enable `bluetooth-central` under Background Modes.

```xml
<key>NSBluetoothAlwaysUsageDescription</key>
<string>Bluetooth is used to connect to Sesame devices.</string>
<key>NSBluetoothPeripheralUsageDescription</key>
<string>Bluetooth is used to communicate with Sesame devices.</string>
```

### 3. Initialize

Initialize `CHBleSupport` at launch. `host` is your `CHBleHost`, which provides registration, restricted-key signing and history/battery upload; `keys` is your `CHKeyPersistence`, which saves and deletes keys. `gatewayTenantId` is the gateway tenant identifier written to a WM2 when it joins Wi-Fi. The SDK does not prescribe a backend or storage. See [CHBleSupport.swift](Sources/SesameSDK/Ble/CHBleSupport.swift).

```swift
CHBleSupport.initialize(host: backend, keys: keyStore, gatewayTenantId: gatewayTenantId)
```

The SDK itself never connects to the cloud. Every step that involves a backend is handed to your app through `CHBleHost`. SesameApp's `BleBackend` forwards them to Biz over the Bridge, which is how this app does it, not something the SDK requires. Using OS3 devices over Bluetooth only needs no server, and can be implemented like this:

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

| Method | Purpose | Without a backend |
| --- | --- | --- |
| `isNetworkAvailable` | Checked before logging in with a restricted key and before uploading history | Return `true` |
| `registerOs3` | Notifies the backend before an OS3 device is registered; registration continues once it reports success. The key is agreed locally between the app and the device and does not depend on what the backend returns | Report success |
| `signGuestKey` | Called when logging in with a restricted key (its `secretKey` starts with 16 `0` characters). The backend computes AES-CMAC of `token` with the device's real key and returns it as a hex string | Report failure; never called unless you use restricted keys |
| `shouldUploadHistory`, `postHistory` | When the former returns `true`, each history record read from the device is passed to `postHistory`; the SDK deletes the record from the device only after success is reported | Return `false` from `shouldUploadHistory` |
| `postBatteryData` | Called when the device reports battery data. The percentage you report is delivered through `onBatteryPercentageChanged` | Report failure |
| `postFirmwareVersion` | Reports the firmware version after it is read | Report success |
| `registerOs2` | Registers an OS2 device and needs a server signature (OS2 receives fixes for known bugs only, no new features) | Report failure |

### 4. Discover and register a device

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

After registration the generated key is passed to `CHKeyPersistence.save`. Restore a saved key (`savedKey` below) with `restoreDevice` and operate the device after BLE login:

```swift
if let device = CHBluetoothCenter.shared.restoreDevice(savedKey) {
    device.delegate = statusDelegate
    device.connect { _ in }
    // After BLE login, for a CHSesame5-compatible device:
    (device as? CHSesame5)?.toggle(historytag: historyTag) { _ in }
}
```

## Project structure

| Path | Description |
| --- | --- |
| `Package.swift` | Swift Package definition exposing `SesameSDK` and `AESc` |
| `Sources/SesameSDK` | BLE, OS2/OS3 devices, host contract (`CHBleSupport`) |
| `Sources/SesameSDK/Ble/SesameOS3` | Currently maintained OS3 implementations |
| `SesameApp/SesameApp` | iOS app: WKWebView host (`App`), Bridge (`Bridge`), BLE and settings (`Ble`), keys and legacy data (`Data`), push (`Push`), auto unlock (`AutoUnlock`), external page and startup cover (`UI`) |
| `SesameApp/NotificationService` | Notification Service Extension for push image attachments |
| `SesameApp/SesameWatch` | Apple Watch app |
| `SesameApp/SesameWatchWidget` | Apple Watch complications |
| `SesameApp/SesameApp/Gateway` | Gateway REST client for Siri and Watch (shared by both targets) |
| `SesameApp/Config` | Biz page domain (xcconfig) |

## OS3 device architecture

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

### Maintained products

The product range is defined by `CHProductModel` and grouped by the actual Device implementation.

| Device implementation | Products |
| --- | --- |
| `CHSesame5Device` | Sesame 5, Sesame 5 Pro, Sesame 5 US, Sesame 6, Sesame 6 Pro, Sesame 6 Pro SlidingDoor, Sesame miwa, BLE Connector 1 |
| `CHSesameBike2Device` | Sesame Bike 2 |
| `CHSesameBike3Device` | Sesame Bike 3 (with fingerprint capability) |
| `CHSesameBot2Device` | Sesame Bot 2, Sesame Bot 3 |
| `CHSesameBiometricDeviceImpl` | Open Sensor 1/2, Remote, Remote Nano, Sesame Touch 1/1 Pro/2/2 Pro, Sesame Face 1/1 Pro/1 AI/1 Pro AI/2/2 Pro/2 AI/2 Pro AI/3 |
| `CHHub3Device` | Hub 3, Hub 3 Pro |

> Known-bug fixes only, no new features: Sesame 3 (`sesame2`), WiFi Module 2 (`wifiModule2`), Sesame Bot 1 (`sesameBot`), Sesame Bike 1 (`bikeLock`), and Sesame 4 (`sesame4`). The same applies to the SesameOS2 implementations.

### Biometric capabilities

`CHSesameBiometricDeviceImpl` assembles capabilities based on each product profile.

| Product family | Capabilities |
| --- | --- |
| Touch | Card, fingerprint |
| Touch Pro | Card, fingerprint, passcode |
| Face | Card, fingerprint, palm, face |
| Face Pro | Card, fingerprint, passcode, palm, face |
| Face AI | Palm, face |
| Face Pro AI | Passcode, palm, face |

Related APIs: `CHCardCapable`, `CHFingerPrintCapable`, `CHPassCodeCapable`, `CHPalmCapable`, `CHFaceCapable`, and `CHRemoteNanoCapable`.

## Maintenance policy

- Add new products to `CHProductModel` and map them to the corresponding OS3 Device implementation.
- Keep shared behavior in base classes; implement product differences through dedicated implementations or Capability composition.
- `Sources/SesameSDK/Ble/SesameOS2` contains legacy compatibility code: it receives fixes for known bugs only, no new features.

## Internal development

The Biz page domain is `SESAME_WEB_HOST` in `SesameApp/Config/App.xcconfig`, written to `SesameWebHost` and `WKAppBoundDomains` in Info.plist. Release uses `biz.candyhouse.co` (HTTPS). For Debug, set either `localhost` (the Biz dev server at `http://localhost:3000`) or a staging domain (HTTPS) yourself. On a device, `localhost` is the phone itself: to reach the local server, set `SESAME_DEV_MAC_IP` to the Mac's LAN IP. The app (Debug only) then listens on the phone's `localhost:3000` and forwards to the Mac's `IP:3000` (like `adb reverse`), so the page stays at `http://localhost:3000`. Allow the Local Network permission on first run; the phone and the Mac must be on the same LAN. Leave `SESAME_DEV_MAC_IP` empty for the simulator and staging domains. Do not commit these edits.

If you are not changing Biz, set the Debug `SESAME_WEB_HOST` to `biz.candyhouse.co` to load production Biz; you then do not need to run Biz.

To change Biz as well, clone it next to this repository with `git clone https://github.com/CANDY-HOUSE/biz.candyhouse.co.git Biz3`, then run these in two terminals from the parent directory. Keep the Biz dev server running:

```bash
# Terminal 1: Biz3
cd Biz3
nvm use
yarn install --frozen-lockfile
yarn dev
```

```bash
# Terminal 2: iOS (or open SesameApp.xcodeproj in Xcode and run)
cd <this repository>/SesameApp
xcodebuild -project SesameApp.xcodeproj -scheme SesameApp -destination 'platform=iOS Simulator,name=iPhone 18 Pro' build
```

The gateway configuration used by Siri, the Watch and WiFi Module 2 is `SesameApp/SesameApp/Resources/sesamegateway.json`. The public repository carries a public version of this file in which `gatewayTenantId` is a placeholder; replace it with your own value to use WiFi Module 2.

The bundle ID `co.candyhouse.sesame2`, App Group `group.candyhouse.widget` and Keychain access group are unchanged from the previous native app, so an over-the-top install keeps existing data.

## Responsibilities

Biz implements business rules, state, page interaction and cloud requests. iOS provides the WKWebView, BLE, permissions, persistence and OS features. The Bridge verifies the trusted origin and carries requests, responses and events; it holds no business logic.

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

- Page → native: `webkit.messageHandlers.sesameNative`, accepted only from the main frame whose scheme, host and port match `SesameWebOrigin`.
- Native → page: `__sesameNativeReceive`. The message formats (`{action, requestId, ...}`, `{type, data}`) and action names match Android.
- When the main document changes, the Bridge advances its generation and drops unfinished requests and late replies.
- External pages open in a separate WKWebView without the Bridge; http, mailto and tel go to the system. Camera and microphone are granted only to the trusted origin.
- Universal Links and the in-app browser accept `https://biz.candyhouse.co/assistant#<handoff-code>` with exactly 64 lowercase hexadecimal characters. Once Biz is ready, iOS forwards the route through the same `navigate` event used for notifications. Biz verifies the account and resumes the conversation. Universal Links require the app ID and the `/assistant` path in the Biz site's `apple-app-site-association` file.
- iOS has no back key: a swipe from the left edge sends `back` to Biz (nothing happens on a root tab).

Keys are stored in the Keychain (`AfterFirstUnlockThisDeviceOnly`, shared access group), never in WebView storage. Keys in the previous app's `CHDeviceModel.sqlite` move to the Keychain on first launch, and the old file is deleted only after every key reads back. `home.deviceKey` returns only visible or not-yet-uploaded keys.

A login from the previous native app is not carried over, so users sign in again, and KeyHandoff syncs the keys stored on the device.
