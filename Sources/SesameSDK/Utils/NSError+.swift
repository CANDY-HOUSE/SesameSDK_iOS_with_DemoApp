//
//  NSError+.swift
//  Sesame2SDK
//
//  Created by YuHan Hsiao on 2020/7/3.
//  Copyright © 2020 CandyHouse. All rights reserved.
//

import Foundation

public extension NSError {
    static let parseError = NSError(domain: "Sesame2SDK", code: 480, userInfo: ["message": "Data parse failed"])
    static let blePoweredOff = NSError(domain: "CBCentralManager", code: 4, userInfo: ["message": "Bluetooth is off"])
    static let bleUnauthorized = NSError(domain: "CBCentralManager", code: 5, userInfo: ["message": "unauthorized"])
    static let registerError = NSError(domain: "Sesame2SDK", code: 500, userInfo: ["message": "registerError"])
    static let bleInvalidAction = NSError(domain: "Sesame2SDK", code: 7, userInfo: ["message": "bleInvalidAction"])
    static let deviceStatusNotReceiveBLE = NSError(domain: "Sesame2SDK",
                                                   code: -2,
                                                   userInfo: ["message": "without receivedBle"])
    static let deviceNotLoggedIn = NSError(domain: "Sesame2SDK",
                                           code: -1,
                                           userInfo: ["message": "Sesame BLE unlogin"])
    static let peripheralEmpty = NSError(domain: "CBCentralManager",
                                         code: CHBluetoothCenter.shared.centralManager.state.rawValue,
                                         userInfo: ["message": "ble peripheral empty"])
    static let syncTimeError = NSError(domain: "SesameSDK", code: 0, userInfo: ["message": "sync time error"])
    static let deviceStatusNotReadyToRegister = NSError(domain: "SesameSDK", code: 0, userInfo: ["message": "not ready to register"])
    static let getVersionTagFailed = NSError(domain: "SesameSDK", code: 0, userInfo: ["message": "getVersionTag failed"])
    static let sesameLockNotInLockRangeError = NSError(domain: "co.candyhouse.SesameSDK",
                                                      code: 0,
                                                      userInfo: ["message": "isInLockRange"])
    static let noDataError = NSError(domain: "sesame2", code: 0, userInfo: ["message": "no data"])
    static let notSupported = NSError(domain: "Sesame2SDK", code: 0, userInfo: ["message": "Not Supported"])
    static let credentialNameTooLong = NSError(domain: "Sesame2SDK", code: 601, userInfo: ["message": "Credential name exceeds 20 bytes"])
}


 
