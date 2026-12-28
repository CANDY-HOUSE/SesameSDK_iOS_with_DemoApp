//
//  CHPassCodeCapable.swift
//  SesameSDK
//
//  Created by wuying on 2025/4/1.
//  Copyright © 2025 CandyHouse. All rights reserved.
//
import Foundation

public protocol CHPassCodeCapable: CHDevice ,CHSesameConnector {
    
    func passCodes(result: @escaping(CHResult<CHEmpty>))
    func passCodeDelete(ID: String, result  : @escaping(CHResult<CHEmpty>))
    /// - Parameter hexName: 名称的十六进制字符串。
    func passCodeChange(ID: String, hexName: String, result  : @escaping(CHResult<CHEmpty>))
    func passCodeModeGet(result  : @escaping(CHResult<UInt8>))
    func passCodeModeSet(mode: UInt8, result  : @escaping(CHResult<CHEmpty>))
    func passCodeBatchAdd(data: Data, progressCallback: ((Int, Int) -> Void)?, result: @escaping (CHResult<CHEmpty>))
    /// - Parameter nameUUID: 名称的 UUID（v4）。设备只存它，开锁历史也只带它；名称的文字存在云端。
    func passCodeAdd(id: Data, nameUUID: UUID, result: @escaping (CHResult<CHEmpty>))

    func registerEventDelegate(_ delegate: CHPassCodeDelegate)
    func unregisterEventDelegate(_ delegate: CHPassCodeDelegate)
    
}
