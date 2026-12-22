//
//  CHSesameBike2.swift
//  SesameSDK
//
//  Created by JOi Chao on 2023/5/30.
//  Copyright © 2023 CandyHouse. All rights reserved.
//

import Foundation

public protocol CHSesameBike2: CHSesameLock {
    func unlock(historytag:Data? ,result: @escaping (CHResult<CHEmpty>))
}


/*
MechStatus:機械狀態
*/
struct CHSesameBike2MechStatus: CHSesameProtocolMechStatus {
    let battery: UInt16 // 第一與第二個byte
    let flags: UInt8 // 拆開byte用
    var isInLockRange: Bool { return flags & 2 > 0 }

    static func fromData(_ buf: Data) -> CHSesameBike2MechStatus? {
        return buf.loadStruct(self)
    }
}
