//
//  Sesame2BleDevice.swift
//  sesame2-sdk
//
//  Created by tse on 2023/5/11.
//  Copyright © 2019 CandyHouse. All rights reserved.
//

import Foundation

class CHSesame2Device: CHSesameOS2, CHSesame2, CHDeviceUtil {

    var advertisement: BleAdv? {
        didSet{
            guard let advertisement = advertisement  else {
                deviceStatus = .noBleSignal()
                return
            }
            setAdv(advertisement)
        }
    }
    
    var mechSetting: CHSesame2MechSettings?


    var fwVersion: UInt8?

    override var registeredStatus: CHDeviceStatus { .noSettings() }

    override func onGattSesamePublish(itemCode: SesameItemCode, data: Data) {
        super.onGattSesamePublish(itemCode: itemCode, data: data)
        onGattSesame2Publish(itemCode: itemCode, data: data)
    }
}
