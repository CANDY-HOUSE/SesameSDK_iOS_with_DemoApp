//
//  BikeLockPayload.swift
//  SesameSDK
//
//  Created by Wayne Hsiao on 2020/10/15.
//  Copyright © 2020 CandyHouse. All rights reserved.
//

import Foundation

// MARK: - Payload
public struct CHSesameBikeMechSettings {
    public  var secs: BikeLockUnlockSecs
    public  var padding1: UInt8 = 0
    public  var padding2: UInt16 = 0
    public var padding3: UInt16 = 0
    public var padding4: UInt16 = 0
    public var padding5: UInt16 = 0
}

struct BikeLockMechStatus: CHSesameProtocolMechStatus {
    let battery: UInt16
    let target: Int16    // Padding, no usage
    let padding2: Int16
    let retCode: UInt8   // 0或1, 1表示Bike完成unlock動作(經由BLE command及手動)及lock動作(只能經由手動),有新的history產生
    let flags: UInt8     // bit0 : isMoving, bit1 : isInLockRange, bit2 : isInUnlockRange

    var isInLockRange: Bool { return flags & 2 > 0 }
    var isInUnlockRange: Bool { return flags & 4 > 0 }

    static func fromData(_ buf: Data) -> BikeLockMechStatus? {
        return to(buf)
    }
}

// MARK: - Response
struct BikeLockLoginResponsePayload {
    var systemTime: UInt32
    var fwVersion: UInt8
    var userCnt: UInt8
    var historyCnt: UInt8
    var flags: UInt8
    var mechSetting: CHSesameBikeMechSettings
    var mechStatus: BikeLockMechStatus

    static func fromData(_ buf: Data) -> BikeLockLoginResponsePayload? {
        if buf.count == 30 {
            //TODO For bad payload with autolock
            let offset = buf.indices.lowerBound
            let newBuf = buf[offset...offset + 7] + buf[offset + 10...offset + 29]
            return to(newBuf)
        }
        return to(buf)
    }

    func bikeLockTimeFromNowTime() -> Int64 {
        return Int64(Date().timeIntervalSince1970) - Int64(systemTime)
    }
}

public struct BikeLockUnlockSecs {
    public   var forward: UInt8  // 單位為0.1秒,預設值為10,代表1秒 ,為進行解鎖時,馬達進行1之3動作,往前轉的時間
    public   var hold: UInt8     // 單位為0.1秒,預設值為2,代表0.2秒,為進行解鎖時,馬達進行2之3動作,原地不動的時間
    public  var backward: UInt8 // 單位為0.1秒,預設值為10,代表1秒 ,為進行解鎖時，馬達進行3之3動作,往後轉的時間
}
