//
//  CHSesameBikeDevice+GattReceiver.swift
//  SesameSDK
//
//  Created by tse on 2023/5/11.
//  Copyright © 2020 CandyHouse. All rights reserved.
//

import Foundation

extension CHSesameBikeDevice {

    func onBikeLockGattPublish(itemCode: SesameItemCode, data: Data) {
        switch itemCode {
        case .mechStatus:
            if let bikeLockStatus = BikeLockMechStatus.fromData(data) {
                mechStatus = bikeLockStatus
                self.deviceStatus = mechStatus!.isInLockRange ? .locked() : mechStatus!.isInUnlockRange ? .unlocked() : .moved()
                postBatteryData(data[0..<2].toHexString()) { res in
                    if case .success(let resp) = res {
                        self.notifyBatteryPercentageChanged(percentage: resp.data)
                    }
                }
            }

        case .login:
            if let payload = BikeLockLoginResponsePayload.fromData(data) {
                self.mechStatus = payload.mechStatus
            }
        default:
            L.d("Ignore pub \(itemCode)")
        }
    }
}
