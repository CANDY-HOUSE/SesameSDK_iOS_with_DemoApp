//
//  Sesame2Payload.swift
//  sesame2-sdk
//  Created by Cerberus on 2019/08/24.
//  Copyright © 2019 CandyHouse. All rights reserved.
//

import Foundation

func to<T>(_ buf: Data) -> T? {
    return buf.loadStruct(T.self)
}

// MARK: - Request
struct Sesame2Payload {
    var opCode: Sesame2OpCode
    var itemCode: SesameItemCode
    var data: Data

    init(_ opCode: Sesame2OpCode, _ itemCode: SesameItemCode, _ data: Data? = nil) {
        self.opCode = opCode
        self.itemCode = itemCode
        self.data = data ?? Data()
    }

    func toDataWithHeader() -> Data {
        let itemCodeData = itemCode.rawValue.data
        let opCodeData =   opCode.rawValue.data
        let header = opCodeData + itemCodeData

        return  header + data
    }

    func toDataWithHeader(withCipher cipher: Sesame2BleCipher) throws  -> Data {
        return try cipher.encrypt(toDataWithHeader())
    }

}

// MARK: - Parse
struct Sesame2NotifyPayload {
    let opCode: Sesame2OpCode?
    let payload: Data
    
    init(data: Data) {
        var content = data.copyData
        if content.isEmpty {
            self.opCode = .undefine
            self.payload = Data()
        } else {
            self.opCode = Sesame2OpCode(rawValue: content[0...0].toUInt8())
            self.payload = content[1...].copyData
        }
    }
}

struct Sesame2CmdResponsePayload {
    let cmdItCode: SesameItemCode
    let cmdOpCode: Sesame2OpCode
    let cmdResultCode: SesameResultCode
    let data: Data
    
    init?(_ data: Data) {
        let content = data.copyData
        guard content.count >= 3 else { return nil }
        self.cmdItCode = SesameItemCode(rawValue: content[0]) ?? SesameItemCode.none
        self.cmdOpCode = Sesame2OpCode(rawValue: content[1]) ?? .undefine
        self.cmdResultCode = SesameResultCode(rawValue: content[2]) ?? .unknown
        self.data = content[3...].copyData
    }
}

// MARK: - Response
struct Sesame2LoginResponsePayload {
    var systemTime: UInt32
    var fwVersion: UInt8
    var userCnt: UInt8
    var historyCnt: UInt8
    var flags: UInt8
    var mechSetting: CHSesame2MechSettings
    var mechStatus: Sesame2MechStatus

    static func fromData(_ buf: Data) -> Sesame2LoginResponsePayload? {
        if buf.count == 30 {
            //TODO For bad payload with autolock
            let offset = buf.indices.lowerBound
            let newBuf = buf[offset...offset + 7] + buf[offset + 10...offset + 29]
            return to(newBuf)
        }
        return to(buf)
    }

    func sesame2TimeFromNowTime() -> Int64 {
        return Int64(Date().timeIntervalSince1970) - Int64(systemTime)
    }
}

public struct CHSesame2MechSettings {
    public  var lockPosition: Int16
    public  var unlockPosition: Int16
    public  var lockRangeMin: Int16
    public  var lockRangeMax: Int16
    public  var unlockRangeMin: Int16
    public  var unlockRangeMax: Int16

    static func fromData(_ buf: Data) -> CHSesame2MechSettings? {
        return to(buf)
    }

    func isConfigured() -> Bool {
        return lockPosition != INT16_MIN && unlockPosition != INT16_MIN
    }
}

struct Sesame2MechStatus: CHSesameProtocolMechStatus {
    let battery: UInt16
    let target: Int16
    let position: Int16
    let retCode: UInt8
    let flags: UInt8
    var isInLockRange: Bool { return flags & 2 > 0 }
    var isInUnlockRange: Bool { return flags & 4 > 0 }

    static func fromData(_ buf: Data) -> Sesame2MechStatus? {
        return to(buf)
    }
}

struct Sesame2VersionTag {
    typealias GitRevision = (UInt32, UInt32, UInt32, UInt32, UInt32, UInt32, UInt32, UInt32)

    var timestamp: Int32
    var revision: GitRevision

    var gitRevision: String {
        return withUnsafeBytes(of: revision, {
            String(decoding: $0, as: UTF8.self).remove("\0")
        })
    }

    static func fromData(_ buf: Data) -> Sesame2VersionTag? {
        return to(buf)
    }
}

struct Sesame2DFUConfiguration {
    var enabled: Int8

    public init(enabled: Bool) {
        self.enabled = enabled ? 1 : 0
    }

    mutating func toData() -> Data {
        return Data(bytes: &self, count: MemoryLayout<Sesame2DFUConfiguration>.size)
    }
}

struct Sesame2Autolock {
    var seconds: Int16
    static func fromData(_ buf: Data) -> Sesame2Autolock? {
        return to(buf)
    }

    init(_ seconds: Int16) {
        self.seconds = seconds
    }

    mutating func toData() -> Data {
        return Data(bytes: &self, count: MemoryLayout<Sesame2Autolock>.size)
    }
}
