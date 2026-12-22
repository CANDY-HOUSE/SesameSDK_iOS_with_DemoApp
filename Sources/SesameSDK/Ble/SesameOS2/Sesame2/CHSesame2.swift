//
//  CHSesame2.swift
//  SesameSDK
//
//  Created by tse on 2020/7/29.
//  Copyright © 2020 CandyHouse. All rights reserved.
//
import Foundation

public protocol CHSesame2: CHSesameLock {
    var mechSetting: CHSesame2MechSettings? { get }
    func getVersionTag(result: @escaping (CHResult<String>))
    func getAutolockSetting(result: @escaping (CHResult<Int>))
    func lock(historytag:Data? ,result: @escaping (CHResult<CHEmpty>))
    func unlock(historytag:Data? ,result: @escaping (CHResult<CHEmpty>))
    func toggle(historytag:Data? ,result: @escaping (CHResult<CHEmpty>))
    func enableAutolock(historytag:Data? ,delay: Int, result: @escaping (CHResult<Int>))
    func configureLockPosition(historytag:Data? ,lockTarget: Int16, unlockTarget: Int16,result: @escaping (CHResult<CHEmpty>))
}

extension CHSesame2 {
    public func configureLockPosition(lockTarget: Int16, unlockTarget: Int16,result: @escaping (CHResult<CHEmpty>)) {
        configureLockPosition(historytag: nil,lockTarget: lockTarget, unlockTarget: unlockTarget, result: result)
    }
}
