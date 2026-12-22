//
//  CHSesameBot.swift
//  SesameSDK
//
//  Created by Wayne Hsiao on 2020/10/12.
//  Copyright © 2020 CandyHouse. All rights reserved.
//

import Foundation

public protocol CHSesameBot: CHSesameLock {

    var mechSetting: CHSesameBotMechSettings? { get set }
    func click(historytag:Data? ,result: @escaping (CHResult<CHEmpty>))
    func updateSetting(historytag: Data?, setting: CHSesameBotMechSettings, result: @escaping CHResult<CHEmpty>)
}
