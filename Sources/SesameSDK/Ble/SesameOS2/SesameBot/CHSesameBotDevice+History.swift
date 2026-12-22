//
//  CHSwitchDevice+History.swift
//  SesameSDK
//
//  Created by Wayne Hsiao on 2020/10/12.
//  Copyright © 2020 CandyHouse. All rights reserved.
//

extension CHSesameBotDevice {

    func readHistoryCommand(_ result: @escaping (CHResult<CHEmpty>))  {
        if (!self.isBleAvailable(result)) { return }
        do {
            let isInternetReachable = CHBleSupport.host.isNetworkAvailable()
            let deleteHistory = isInternetReachable == true ? "01":"00"
            
            self.sendCommand(.init(.read, .history, deleteHistory.hexStringtoData())) { (result) in
                
                if result.cmdResultCode == .success {
                    if isInternetReachable == true {
                        self.readHistoryCommand() { _ in }
                    }
                }
            }
        }
    }
}
