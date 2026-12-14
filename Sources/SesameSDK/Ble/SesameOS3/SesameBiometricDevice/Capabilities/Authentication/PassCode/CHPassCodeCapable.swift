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
    /// - Parameter hexName: 名称的文字，不是十六进制；以 UTF-8 写入，最多 20 字节。
    func passCodeAdd(id: Data, hexName: String, result: @escaping (CHResult<CHEmpty>))

    func registerEventDelegate(_ delegate: CHPassCodeDelegate)
    func unregisterEventDelegate(_ delegate: CHPassCodeDelegate)
    
}
