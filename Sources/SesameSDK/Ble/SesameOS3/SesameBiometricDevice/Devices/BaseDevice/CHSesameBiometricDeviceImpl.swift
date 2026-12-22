//
//  CHSesameBiometricDeviceImpl.swift
//  SesameSDK
//
//  Created by frey Mac on 2026/4/3.
//  Copyright © 2026 CandyHouse. All rights reserved.
//

import Foundation

class CHSesameBiometricDeviceImpl: CHSesameOS3,
                                   CHSesameBiometricDevice,
                                   CHDeviceUtil,
                                   CHDevice,
                                   CHCardCapable,
                                   CHFingerPrintCapable,
                                   CHPassCodeCapable,
                                   CHPalmCapable,
                                   CHFaceCapable{

    let supportedCapabilities: Set<BiometricCapability>

    private var _advertisement: BleAdv?
    private var _sesame2Keys = [String: String]()
    private var eventHandlers: [SesameItemCode: (SesameItemCode, Data) -> Void] = [:]

    let delegateManager = CHDelegateManager()

    public var triggerDelaySetting: CHRemoteBaseTriggerSettings?

    private var _radarPayload: Data = Data([0x33, 0x10, 0x00, 0x00, 0x00])
    public var radarPayload: Data {
        get { return _radarPayload }
        set {
            _radarPayload = newValue
            notifyRadarReceive(payload: _radarPayload)
        }
    }
    init(supportedCapabilities: Set<BiometricCapability>) {
        self.supportedCapabilities = supportedCapabilities
        super.init()
    }

    required override init() {
        self.supportedCapabilities = []
        super.init()
    }

    public var sesame2Keys: [String: String] {
        get { return _sesame2Keys }
        set {
            _sesame2Keys = newValue
            (self.delegate as? CHSesameConnectorDelegate)?.onSesame2KeysChanged(device: self, sesame2keys: _sesame2Keys)
            notifySesameKeysChanged()
        }
    }

    public var advertisement: BleAdv? {
        get { return _advertisement }
        set {
            _advertisement = newValue

            guard let advertisement = _advertisement else {
                deviceStatus = .noBleSignal()
                return
            }
            setAdv(advertisement)
        }
    }

    public func registerEventHandler(for itemCode: SesameItemCode,
                                     handler: @escaping (SesameItemCode, Data) -> Void) {
        eventHandlers[itemCode] = handler
    }

    override func onGattSesamePublish(_ payload: SesameOS3PublishPayload) {
        super.onGattSesamePublish(payload)

        let itemCode = payload.itemCode
        let data = payload.payload

        if registerHandlers(itemCode: itemCode, payload: data) {
            return
        }

        if let handler = eventHandlers[itemCode] {
            handler(itemCode, data)
            return
        }

        L.d("!![BiometricDevice][Unhandled pub][\(itemCode.rawValue)]")
    }

    public func registerProtocolDelegate(_ delegate: AnyObject, for type: Any.Type) {
        delegateManager.register(delegate, for: type)
    }

    public func unregisterProtocolDelegate(_ delegate: AnyObject, for type: Any.Type) {
        delegateManager.unregister(delegate, for: type)
    }

    public func notifyProtocolDelegates<T>(_ type: T.Type, handler: (T) -> Void) {
        delegateManager.notify(type, handler: handler)
    }


    /// 分包发送：设备每包先回包，收齐后才写 flash，所以收到成功就发下一包。
    func sendBatch(_ itemCode: SesameItemCode, _ data: Data, progress: ((Int, Int) -> Void)?, result: @escaping CHResult<CHEmpty>) {
        if !isBleAvailable(result) { return }
        let total = (data.count + CHSesameBiometricDeviceImpl.batchPayloadSize - 1) / CHSesameBiometricDeviceImpl.batchPayloadSize
        func send(_ index: Int) {
            let start = index * CHSesameBiometricDeviceImpl.batchPayloadSize
            guard start < data.count else {
                result(.success(CHResultStateNetworks(input: CHEmpty())))
                return
            }
            DispatchQueue.main.async {
                progress?(index + 1, total)
            }
            let end = min(start + CHSesameBiometricDeviceImpl.batchPayloadSize, data.count)
            let packet = UInt16(start).reversedBytes + UInt16(data.count).reversedBytes + data[data.startIndex + start ..< data.startIndex + end]
            sendCommand(.init(itemCode, packet)) { response in
                if response.cmdResultCode == .success {
                    send(index + 1)
                } else {
                    result(.failure(NSError(domain: "BatchAdd", code: -1, userInfo: [NSLocalizedDescriptionKey: "Failed at packet \(index + 1)"])))
                }
            }
        }
        send(0)
    }

    private static let batchPayloadSize = 209
}
