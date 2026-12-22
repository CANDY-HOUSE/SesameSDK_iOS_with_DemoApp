//
//  Sesame2BleDevice+History.swift
//  Sesame2SDK
//
//  Created by Tse on 2019/10/07.
//  Copyright © 2019 Candyhouse. All rights reserved.
//
import Foundation
extension CHSesame2Device {

    func readHistoryCommand(_ result: @escaping (CHResult<CHEmpty>))  {
        if !self.isBleAvailable(result) {
            return
        }
        guard let fwVersion = fwVersion, fwVersion > 0 else {
            return
        }
        do {
            let isInternetReachable = CHBleSupport.host.isNetworkAvailable()
            let deleteHistory = isInternetReachable == true ? "01":"00"
            self.sendCommand(.init(.read, .history, deleteHistory.hexStringtoData())) { (result) in
                if result.cmdResultCode == .success {
                    let histItem = result.data.copyData
                    self.postProcessHistory(histItem)
                    if isInternetReachable == true {
                        self.readHistoryCommand() { _ in }
                    }
                }
            }
        }
    }
}

extension CHSesame2Device {
    func postProcessHistory(_ historyData: Data) {
        CHBleSupport.host.postHistory(deviceId: deviceId, historyHex: historyData.toHexString(), os3: false) { _ in }
    }
}

