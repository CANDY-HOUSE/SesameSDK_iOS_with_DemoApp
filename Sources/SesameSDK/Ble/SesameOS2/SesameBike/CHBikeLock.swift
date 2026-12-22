//
//  CHSesameBike.swift
//  SesameSDK
//
//  Created by Wayne Hsiao on 2020/10/12.
//  Copyright © 2020 CandyHouse. All rights reserved.
//

import Foundation

public protocol CHSesameBike: CHSesameLock {
    func unlock(historytag:Data? ,result: @escaping (CHResult<CHEmpty>))
}
