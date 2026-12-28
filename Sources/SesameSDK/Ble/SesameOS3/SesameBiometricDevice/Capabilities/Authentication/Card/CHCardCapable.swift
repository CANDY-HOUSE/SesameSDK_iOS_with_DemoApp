//
//  CHCardCapable.swift
//  SesameSDK
//
//  Created by wuying on 2025/4/1.
//  Copyright © 2025 CandyHouse. All rights reserved.
//

import Foundation

public protocol CHCardCapable: CHDevice ,CHSesameConnector {
    
    func cards(result: @escaping(CHResult<CHEmpty>))
    func cardDelete(ID: String, result  : @escaping(CHResult<CHEmpty>))
    /// - Parameter hexName: 名称的十六进制字符串。
    func cardsChange(ID: String, hexName: String, result  : @escaping(CHResult<CHEmpty>))
    func cardsModeGet(result  : @escaping(CHResult<UInt8>))
    func cardsModeSet(mode: UInt8, result  : @escaping(CHResult<CHEmpty>))
    /// - Parameter nameUUID: 名称的 UUID（v4）。设备只存它，开锁历史也只带它；名称的文字存在云端。
    func cardAdd(id: Data, nameUUID: UUID, result: @escaping (CHResult<CHEmpty>))
    func cardBatchAdd(data: Data, progressCallback: ((Int, Int) -> Void)?, result: @escaping (CHResult<CHEmpty>))
    
    func registerEventDelegate(_ delegate: CHCardDelegate)
    func unregisterEventDelegate(_ delegate: CHCardDelegate)
}
