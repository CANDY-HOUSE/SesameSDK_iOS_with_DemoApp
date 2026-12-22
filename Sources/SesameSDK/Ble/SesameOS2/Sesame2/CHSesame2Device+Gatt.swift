//
//  Sesame2BleDeviceGattRx.swift
//  sesame2-sdk
//
//  Created by Cerberus on 2019/08/19.
//  Copyright © 2019 CandyHouse. All rights reserved.
//

import Foundation
extension CHSesame2Device {

    func onGattSesame2Publish(itemCode: SesameItemCode, data: Data) {
        switch itemCode {
        case .mechSetting:
            if let sesame2setting = CHSesame2MechSettings.fromData(data) {
                mechSetting = sesame2setting
            }
        case .mechStatus:
            if let sesame2Status = Sesame2MechStatus.fromData(data) {
                if sesame2Status.retCode != 0 || sesame2Status.target == -32768 {
                    self.readHistoryCommand(){_ in}
                }
                mechStatus = sesame2Status
                self.deviceStatus = mechStatus!.isInLockRange  ? .locked() : mechStatus!.isInUnlockRange ? .unlocked() : .moved()
                postBatteryData(data[0..<2].toHexString()) { res in
                    if case .success(let resp) = res {
                        self.notifyBatteryPercentageChanged(percentage: resp.data)
                    }
                }
            }

        case .login:
            if let payload = Sesame2LoginResponsePayload.fromData(data) {
                self.mechStatus = payload.mechStatus
                self.mechSetting = payload.mechSetting
                self.fwVersion = payload.fwVersion
            }
        default:
            L.d("Ignore pub \(itemCode)")
        }
    }
}
