//
//  CHSesameBikeDevice.swift
//  SesameSDK
//
//  Created by Wayne Hsiao on 2020/10/15.
//  Copyright © 2020 CandyHouse. All rights reserved.
//

import Foundation

final class CHSesameBikeDevice: CHSesameOS2, CHSesameBike, CHDeviceUtil {

    var advertisement: BleAdv? {
        didSet{
            guard let advertisement = advertisement  else {
                deviceStatus = .noBleSignal()
                return
            }

            setAdv(advertisement)

        }
    }

    override func onGattSesamePublish(itemCode: SesameItemCode, data: Data) {
        super.onGattSesamePublish(itemCode: itemCode, data: data)
        onBikeLockGattPublish(itemCode: itemCode, data: data)
    }
}
