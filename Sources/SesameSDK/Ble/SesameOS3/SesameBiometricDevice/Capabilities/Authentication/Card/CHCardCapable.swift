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
    /// - Parameter hexName: 名称的文字，不是十六进制；以 UTF-8 写入，最多 20 字节。
    func cardAdd(id: Data, hexName: String, result: @escaping (CHResult<CHEmpty>))
    func cardBatchAdd(data: Data, progressCallback: ((Int, Int) -> Void)?, result: @escaping (CHResult<CHEmpty>))
    
    func registerEventDelegate(_ delegate: CHCardDelegate)
    func unregisterEventDelegate(_ delegate: CHCardDelegate)
}
