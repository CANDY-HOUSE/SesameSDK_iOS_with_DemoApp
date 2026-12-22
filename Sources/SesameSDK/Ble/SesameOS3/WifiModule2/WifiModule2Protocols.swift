//
//  WifiModule2Protocols.swift
//  SesameSDK
//
//  Created by Wayne Hsiao on 2020/10/5.
//  Copyright © 2020 CandyHouse. All rights reserved.
//


enum WifiModule2ActionCode: UInt8 {
    case none               = 0
    case registerWM2        = 1
    case loginWM2           = 2
    case updateWifiSSID     = 3
    case updateWifiPassword = 4
    case connectWifi        = 5
    case networkStatus      = 6
    case deleteSesame2      = 7
    case addSesame2         = 8
    case initial            = 13
    case cccd               = 14
    case sesame2Keys        = 16
    case resetWM2           = 18
    case scanWifiSSID       = 19
    case openOTAServer      = 126
    case versionTag         = 127
}

public struct CHSSID: Equatable {
    public let name: String
    public let rssi: Int16
    
    public static func == (lhs: CHSSID, rhs: CHSSID) -> Bool {
        return lhs.name == rhs.name
    }
}
