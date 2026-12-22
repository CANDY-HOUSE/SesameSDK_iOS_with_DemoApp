//
//  SwitchProtocols.swift
//  SesameSDK
//
//  Created by Wayne Hsiao on 2020/10/12.
//  Copyright © 2020 CandyHouse. All rights reserved.
//

public enum CHSesameBotUserPreDir: UInt8 {
    case normal = 0
    case reversed = 1
}

public enum CHSesameBotButtonMode: UInt8 {
    case click = 0
    case toggle = 1
}

public struct CHSesameBotLockSecondsConfiguration {
    public var lockSeconds: UInt8
    public var unlockSeconds: UInt8
    public var clickLockSeconds: UInt8
    public var clickHoldSeconds: UInt8
    public var clickUnlockSeconds: UInt8
}
