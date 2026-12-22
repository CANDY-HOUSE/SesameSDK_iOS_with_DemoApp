//
//  CHSwitchDevice.swift
//  SesameSDK
//
//  Created by Wayne Hsiao on 2020/10/12.
//  Copyright © 2020 CandyHouse. All rights reserved.
//

import Foundation

final class CHSesameBotDevice: CHSesameOS2, CHSesameBot, CHDeviceUtil {

    var mechSetting: CHSesameBotMechSettings?
    
    var advertisement: BleAdv? {
        didSet {
            guard let advertisement = advertisement  else {
                deviceStatus = .noBleSignal()
                return
            }
            setAdv(advertisement)
        }
    }

    override func onGattSesamePublish(itemCode: SesameItemCode, data: Data) {
        super.onGattSesamePublish(itemCode: itemCode, data: data)
        onGattSesameBotPublish(itemCode: itemCode, data: data)
    }
}
