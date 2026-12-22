//
//  CHWifiModule2Device+Register.swift
//  SesameSDK
//
//  Created by Wayne Hsiao on 2020/8/19.
//  Copyright © 2020 CandyHouse. All rights reserved.
//

import Foundation

extension CHWifiModule2Device {
    func register(result: @escaping CHResult<CHEmpty>) {
        if isRegistered {
            result(.failure(NSError.bleInvalidAction))
            return
        }
        
        if deviceStatus != .readyToRegister() {
            result(.failure(NSError.bleInvalidAction))
            return
        }
        deviceStatus = .registering()

        sendCommand(.init(.registerWM2, Data(appKeyPair.publicKey)), isCipher: .plaintext) { response in
            if response.cmdResultCode == .success {
                
                guard let shared = try? self.appKeyPair.ecdh(remotePublicKey: response.data.bytes),
                      let ecdh_secret_pre16 = Data(shared)[safeBound: 0...15]?.copyData else {
                    self.disconnect { _ in }
                    result(.failure(NSError.registerError))
                    return
                }
                
                self.cipher = SesameOS3BleCipher(sessionKey: ecdh_secret_pre16,
                                     sessionToken: self.wifiModule2Token!)

                self.isRegistered = true
                self.deviceStatus = CHDeviceStatus.waitApConnect()
                let deviceKey = CHDeviceKey(
                    deviceUUID: self.deviceId,
                    deviceModel: CHProductModel.wifiModule2.deviceModel(),
                    historyTag: nil,
                    keyIndex: "",
                    secretKey: ecdh_secret_pre16.toHexString(),
                    sesame2PublicKey: ""
                )
                self.sesame2KeyData = deviceKey
                CHBleSupport.keys.save(deviceKey)
                result(.success(CHResultStateNetworks(input: CHEmpty())))
            } else {
                self.deviceStatus = .readyToRegister()
                result(.failure(self.errorFromResultCode(response.cmdResultCode)))
            }
        }
    }
}
