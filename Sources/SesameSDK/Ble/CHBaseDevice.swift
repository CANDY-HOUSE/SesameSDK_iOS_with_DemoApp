//
//  CHBaseDevice.swift
//  SesameSDK
//
//  Created by tse on 2023/5/9.
//  Copyright © 2023 CandyHouse. All rights reserved.
//



import CoreBluetooth

class CHBaseDevice: NSObject, BleLinkEvents {
    var productModel: CHProductModel!
    var isGuestKey = false
    var sesame2KeyData: CHDeviceKey? {
        didSet {
            if let sesame2KeyData = sesame2KeyData {
                self.deviceId = sesame2KeyData.deviceUUID
                self.isGuestKey = sesame2KeyData.secretKey.hasPrefix("0000000000000000")
            }
        }
    }
    weak var delegate: CHDeviceStatusDelegate?
    var multicastDelegate = CHMulticastDelegate<CHDeviceStatusAndKeysDelegate>()
    var deviceStatus: CHDeviceStatus = .noBleSignal() {
        didSet{
            if oldValue != deviceStatus {
                self.delegate?.onBleDeviceStatusChanged(device: self as! CHDevice, status: self.deviceStatus)
                notifyBleDeviceStatusChanged()
            }
        }
    }
    var bleTxPower: UInt8 = CHDeviceUnsetBleTxPowerValue {
        didSet {
            guard oldValue != bleTxPower else { return }
            guard let device = self as? CHDevice else { return }
            delegate?.onBleTxPowerReceive(device: device, txPower: bleTxPower)
            notifyBleTxPowerReceive(txPower: bleTxPower)
        }
    }
    lazy var appKeyPair = ECC.generate()
    public var rssi: NSNumber?
    public var isRegistered: Bool = true {
        didSet {
            // 连上时设备还没注册，这条连接不会登录；设备被注册后断开，重连时才登录。
            if isRegistered, deviceStatus == .readyToRegister() {
                disconnect { _ in }
            }
        }
    }
    public var deviceId: UUID!
    var peripheral: CBPeripheral!
    /// 当前的连接，只在蓝牙队列上读写。
    var link: BleLink?
    var linkSpec: BleLink.Spec { .sesame }
    var mechStatus: CHSesameProtocolMechStatus? {
        didSet {
            self.delegate?.onMechStatus(device: self as! CHDevice)
            notifyMechStatusChanged()
        }
    }
    public func disconnect(result: @escaping (CHResult<CHEmpty>)) {
        BleQueue.post {
            self.link?.close()
            result(.success(CHResultStateBLE(input: CHEmpty())))
        }
    }

    public func connect(result: @escaping (CHResult<CHEmpty>)) {
        if CHBluetoothCenter.shared.centralManager.state == .poweredOff {
            result(.failure(NSError.blePoweredOff))
            return
        }
        if CHBluetoothCenter.shared.centralManager.state == .unauthorized {
            result(.failure(NSError.bleUnauthorized))
            return
        }
        BleQueue.post {
            if self.link != nil {
                result(.success(CHResultStateBLE(input: CHEmpty())))
                return
            }
            guard let peripheral = self.peripheral else {
                result(.failure(NSError.peripheralEmpty))
                return
            }
            guard self.deviceStatus == .receivedBle() else {
                result(.failure(NSError.deviceStatusNotReceiveBLE))
                return
            }
            if let secretKey = self.sesame2KeyData?.secretKey, secretKey.hasPrefix("0000000000000000") {
                self.isGuestKey = true
                guard CHBleSupport.host.isNetworkAvailable() else {
                    self.deviceStatus = .waitingForAuth()
                    return
                }
            } else {
                self.isGuestKey = false
            }
            self.deviceStatus = .bleConnecting()
            let link = BleLink(peripheral, self.linkSpec, self)
            self.link = link
            link.open()
            result(.success(CHResultStateBLE(input: CHEmpty())))
            // 连上后限时登录：超时就断开，等下一条广播重连，否则这条连接会一直占着设备。
            _ = BleQueue.schedule(after: CHBaseDevice.loginTimeout) { [weak link] in
                guard let link, self.link === link else { return }
                if [.bleConnecting(), .waitingGatt(), .bleLogining()].contains(self.deviceStatus) {
                    link.close()
                }
            }
        }
    }

    private static let loginTimeout: TimeInterval = 15

    /// 访客钥匙没有密钥，由云端签名后登录。签不出或签名无效就断开，等下一条广播重连。
    func loginWithServerSign(token: String) {
        let signing = link
        (self as! CHDevice).sign(token: token) { result in
            BleQueue.post {
                // 签名期间连接断了或换了，这次签名作废，等重连后再签。
                guard self.link === signing else { return }
                guard case let .success(signed) = result, signed.data.hexStringtoData().count >= 4 else {
                    self.link?.close()
                    return
                }
                (self as! CHDeviceUtil).login(token: signed.data)
            }
        }
    }

    /// 注册没有完成，连接还在就回到可重试的状态。
    func failRegistration(_ error: Error, _ result: CHResult<CHEmpty>) {
        if deviceStatus == .registering() {
            deviceStatus = .readyToRegister()
        }
        result(.failure(error))
    }

    /// 设备没有接受注册：断开，重连后换新的会话再注册。
    func rejectRegistration(_ error: Error, _ result: CHResult<CHEmpty>) {
        failRegistration(error, result)
        link?.close()
    }

    /// 本条连接上要发的指令立即失败，加解密状态作废。
    func onLinkEnded() {}

    func onLinkDiscovering() {
        deviceStatus = .waitingGatt()
    }

    func onLinkReady() {}

    func onLinkSegment(_ type: SesameBleSegmentType, _ data: Data) {}

    // 状态回到无信号时，下一条广播必须能重新连接，所以最后才清广播。
    func onLinkClosed() {
        link = nil
        onLinkEnded()
        var device = self as? CHDeviceUtil
        device?.advertisement = nil
    }

    public func dropKey(result: @escaping (CHResult<CHEmpty>))  {
        delegate = nil
        multicastDelegate.removeAll()
        if let deviceId { CHBleSupport.keys.delete(deviceId: deviceId) }
        deviceStatus = .noBleSignal()
        disconnect(){res in}
        sesame2KeyData = nil
        result(.success(CHResultStateBLE(input: CHEmpty())))
    }


     func setAdv(_ advertisement: BleAdv) {
        peripheral = advertisement.mPeripheral
        isRegistered = advertisement.isRegistered
        rssi = advertisement.rssi
        deviceId = advertisement.deviceID
        productModel = advertisement.productType!
        if deviceStatus == .waitingForAuth(), CHBleSupport.host.isNetworkAvailable() {
            deviceStatus = .receivedBle()
        }
        if deviceStatus == .noBleSignal() {
            deviceStatus = .receivedBle()
        }
    }
}

extension CHBaseDevice {
    func notifyBleDeviceStatusChanged() {
        multicastDelegate.invokeDelegates { invokation in
            invokation.onBleDeviceStatusChanged(device: self as! CHDevice, status: self.deviceStatus)
        }
    }
    
    func notifyMechStatusChanged() {
        multicastDelegate.invokeDelegates { invokation in
            invokation.onMechStatus(device: self as! CHDevice)
        }
    }
    
    func notifySesameKeysChanged() {
        multicastDelegate.invokeDelegates { invokation in
            invokation.onSesame2KeysChanged(device: self as! CHSesameConnector, sesame2keys: [:])
        }
    }
    
    func notifyBatteryPercentageChanged(percentage: Int) {
        multicastDelegate.invokeDelegates { invokation in
            invokation.onBatteryPercentageChanged(device: self as! CHDevice, percentage: percentage)
        }
    }

    func notifyRadarReceive(payload: Data) {
        multicastDelegate.invokeDelegates { invokation in
            invokation.onRadarReceive(device: self as! CHSesameConnector, payload: payload)
        }
    }
    
    func notifySlotFull() {
        multicastDelegate.invokeDelegates { invokation in
            invokation.onSlotFull(device: self as! CHSesameConnector)
        }
    }
    
    func notifySSMSupport(isSupport: Bool) {
        multicastDelegate.invokeDelegates { invokation in
            invokation.onSSMSupport(device: self as! CHSesameConnector, isSupport: isSupport)
        }
    }
    
    func notifyBleTxPowerReceive(txPower: UInt8) {
        multicastDelegate.invokeDelegates { invocation in
            invocation.onBleTxPowerReceive(device: self as! CHDevice, txPower: txPower)
        }
    }
}
