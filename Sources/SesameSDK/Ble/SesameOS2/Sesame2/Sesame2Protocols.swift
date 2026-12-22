//
//  Sesame2Protocols.swift
//  SesameSDK
//
//  Created by tse on 2020/8/22.
//  Copyright © 2020 CandyHouse. All rights reserved.
//

import Foundation


struct CHSesame2LockPositionConfiguration {
    var lockTarget: Int16
    var unlockTarget: Int16
    var lockRangeMin: Int16
    var lockRangeMax: Int16
    var unlockRangeMin: Int16
    var unlockRangeMax: Int16

    init(lockTarget: Int16, unlockTarget: Int16, interval: Int16 = 150) {
        self.lockTarget = lockTarget
        self.lockRangeMin = lockTarget - interval
        self.lockRangeMax = lockTarget + interval
        self.unlockTarget = unlockTarget
        self.unlockRangeMin = unlockTarget - interval
        self.unlockRangeMax = unlockTarget + interval
    }

    mutating func toData() -> Data {
        return Data(bytes: &self, count: MemoryLayout<CHSesame2LockPositionConfiguration>.size)
    }
}

enum Sesame2OpCode: UInt8 {
    case create   = 0x01
    case read     = 0x02
    case update   = 0x03
    case delete   = 0x04
    case sync     = 0x05
    case async    = 0x06
    case response = 0x07
    case publish  = 0x08
    case undefine = 0x10
}
