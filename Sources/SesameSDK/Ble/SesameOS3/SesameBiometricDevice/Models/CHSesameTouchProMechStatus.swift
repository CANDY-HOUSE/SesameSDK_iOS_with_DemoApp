//
//  CHSesameTouchProMechStatus.swift
//  SesameSDK
//
//  Created by wuying on 2025/4/7.
//  Copyright © 2025 CandyHouse. All rights reserved.
//
import Foundation
struct CHSesameTouchProMechStatus: CHSesameProtocolMechStatus {
    let battery: UInt16
    let target: Int16
    let position: Int16
    let flags: UInt8

    static func fromData(_ buf: Data) -> CHSesameTouchProMechStatus? {
        return buf.loadStruct(self)
    }
}
