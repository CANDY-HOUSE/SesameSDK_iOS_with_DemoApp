//
//  CHDevice.swift
//  SesameSDK
//  Copyright © 2020 CandyHouse. All rights reserved.
//

import Foundation
import CoreBluetooth

public protocol CHDeviceStatusDelegate: AnyObject {
    func onBleDeviceStatusChanged(device: CHDevice, status: CHDeviceStatus)
    func onMechStatus(device: CHDevice)
    func onBatteryPercentageChanged(device: CHDevice, percentage: Int)
    func onBleTxPowerReceive(device: CHDevice, txPower: UInt8)
}
public extension CHDeviceStatusDelegate {
    func onBleDeviceStatusChanged(device: CHDevice, status: CHDeviceStatus) {}
    func onMechStatus(device: CHDevice) {}
    func onBatteryPercentageChanged(device: CHDevice, percentage: Int) {}
    func onBleTxPowerReceive(device: CHDevice, txPower: UInt8) {}
}

// MARK: - CHDevice
public protocol CHDeviceStatusAndKeysDelegate: CHDeviceStatusDelegate, CHWifiModule2Delegate {}
public let CHDeviceUnsetBleTxPowerValue: UInt8 = 21
public protocol CHDevice: AnyObject {
    var delegate: CHDeviceStatusDelegate? { get set }
    var multicastDelegate: CHMulticastDelegate<CHDeviceStatusAndKeysDelegate> { get set }
    var rssi: NSNumber? { get }
    var deviceId: UUID! { get }
    var isRegistered: Bool { get }
    var productModel: CHProductModel! { get }
    var deviceStatus: CHDeviceStatus { get set}
    func getKey() -> CHDeviceKey?
    func connect(result: @escaping (CHResult<CHEmpty>))
    func dropKey(result: @escaping (CHResult<CHEmpty>))
    func disconnect(result: @escaping (CHResult<CHEmpty>))
    func getVersionTag(result: @escaping (CHResult<String>))
    func updateFirmware(result: @escaping CHResult<CBPeripheral?>)
    var mechStatus: CHSesameProtocolMechStatus? { get set}
    func register(result: @escaping CHResult<CHEmpty>)
    var bleTxPower: UInt8 { get set }
    func setBleTxPower(txPower: UInt8, result: @escaping (CHResult<CHEmpty>))
}

public extension CHDevice {
    func getKey() -> CHDeviceKey? { return ( self as? CHDeviceUtil)?.sesame2KeyData?.copy()  as? CHDeviceKey }

    func isBleAvailable<T>(_ result: @escaping (CHResult<T>)) -> Bool {
        var isOK = true
        if (CHBluetoothCenter.shared.centralManager.state == .unauthorized) {
            result(.failure(NSError.bleUnauthorized))
            isOK = false
        } else if (CHBluetoothCenter.shared.centralManager.state == .poweredOff) {
            result(.failure(NSError.blePoweredOff))
            isOK = false
        } else if deviceStatus.loginStatus == .unlogined {
            result(.failure(NSError.deviceNotLoggedIn))
            isOK = false
        }
        return isOK
    }
}

internal extension CHDevice {
    func setBleTxPower(txPower: UInt8, result: @escaping (CHResult<CHEmpty>)) {
        result(.failure(NSError.notSupported))
    }
    
    func errorFromResultCode(_ resultCode: SesameResultCode) -> Error {
        resultCode
    }
    
    func setHistoryTag(_ tag: Data, result: @escaping (CHResult<CHEmpty>)) {
        let historyTag = (tag.count > 21) ? tag[0...20].copyData : tag
        if let key = (self as? CHDeviceUtil)?.sesame2KeyData {
            key.historyTag = historyTag
            CHBleSupport.keys.save(key)
        }
        result(.success(CHResultStateNetworks(input: CHEmpty())))
    }
    
    func postBatteryData(_ payload: String, result: @escaping CHResult<Int>) {
        CHBleSupport.host.postBatteryData(deviceId: deviceId, payload: payload, result: result)
    }

    func sign(token: String, result: @escaping CHResult<String>) {
        guard let keyData = getKey() else {
            result(.failure(NSError.noDataError))
            return
        }
        CHBleSupport.host.signGuestKey(deviceId: deviceId, token: token, secretKey: keyData.secretKey, result: result)
    }
}

// MARK: - SesameLock
public protocol CHSesameLock: CHDevice {
    func setHistoryTag(_ tag: Data, result: @escaping (CHResult<CHEmpty>))
}

public protocol CHSesameConnector {
    var sesame2Keys: [String: String] { get }
    func insertSesame(_ device: CHDevice, result: @escaping CHResult<CHEmpty>)
    func removeSesame(tag: String, result: @escaping CHResult<CHEmpty>)
    func setRadarSensitivity(payload: Data, result: @escaping CHResult<CHEmpty>)
}

extension CHSesameConnector {
    func setRadarSensitivity(payload: Data, result: @escaping CHResult<CHEmpty>) {}
    func insertSesame(_ device: CHDevice, result: @escaping CHResult<CHEmpty>){}
    func removeSesame(tag: String, result: @escaping CHResult<CHEmpty>){}
}

public protocol  CHSesameConnectorDelegate : AnyObject{
    func onSesame2KeysChanged(device: CHSesameConnector, sesame2keys: [String: String])
    func onRadarReceive(device: CHSesameConnector, payload: Data)
    func onSlotFull(device: CHSesameConnector)
    func onSSMSupport(device: CHSesameConnector,isSupport: Bool)
}
public extension CHSesameConnectorDelegate {
    func onSesame2KeysChanged(device: CHSesameConnector, sesame2keys: [String: String]){}
    func onRadarReceive(device: CHSesameConnector, payload: Data){}
    func onSlotFull(device: CHSesameConnector){}
    func onSSMSupport(device: CHSesameConnector,isSupport: Bool){}
}
