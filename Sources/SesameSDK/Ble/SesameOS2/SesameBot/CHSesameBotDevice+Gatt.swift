//
//  CHSwitchDevice+GattReceiver.swift
//  SesameSDK
//
//  Created by tse on 2023/5/11.
//  Copyright © 2020 CandyHouse. All rights reserved.
//

import Foundation

extension CHSesameBotDevice {

    func onGattSesameBotPublish(itemCode: SesameItemCode, data: Data) {
        switch itemCode {
        case .mechSetting:
            if let switchSetting = CHSesameBotMechSettings.fromData(data) {
                mechSetting = switchSetting
            }
        case .mechStatus:
            if let switchStatus = SesameBotMechStatus.fromData(data) {
                if(switchStatus.retCode != 0){
                     self.readHistoryCommand(){_ in}
                }
                mechStatus = switchStatus
                self.deviceStatus = mechStatus!.isInLockRange ? .locked() : mechStatus!.isInUnlockRange ? .unlocked() : .moved()
                postBatteryData(data[0..<2].toHexString()) { res in
                    if case .success(let resp) = res {
                        self.notifyBatteryPercentageChanged(percentage: resp.data)
                    }
                }
            }
        case .login:
            if let payload = SesameBotLoginResponsePayload.fromData(data) {
                self.mechStatus = payload.mechStatus
                self.mechSetting = payload.mechSetting
            }
        default:
            L.d("Ignore pub \(itemCode)")
        }
    }
}
