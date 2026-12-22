//
//  CHSesameOS2+Register.swift
//  SesameSDK
//
//  Copyright © 2026 CandyHouse. All rights reserved.
//

import Foundation

extension CHSesameOS2 {
    func register(result: @escaping CHResult<CHEmpty>) {
        guard deviceStatus == .readyToRegister(), let sesameToken = mSesameToken else {
            result(.failure(NSError.deviceStatusNotReadyToRegister))
            return
        }
        deviceStatus = .registering()
        sendCommand(.init(.read, .IRER), isCipher: .plaintext) { response in
            guard response.cmdResultCode == .success else {
                self.rejectRegistration(response.cmdResultCode, result)
                return
            }
            guard response.data.count > 16 else {
                self.rejectRegistration(NSError.parseError, result)
                return
            }
            CHBleSupport.host.registerOs2(
                deviceId: self.deviceId,
                appKey: Data(self.appKeyPair.publicKey).base64EncodedString(),
                nonce: sesameToken.base64EncodedString(),
                registrationKey: response.data[16...].toHexString(),
                productType: String(self.productModel.rawValue)
            ) { response in
                BleQueue.post {
                    switch response {
                    case .success(let registration):
                        self.sendRegistration(registration.data, sesameToken, result)
                    case .failure(let error):
                        self.failRegistration(error, result)
                    }
                }
            }
        }
    }

    private func sendRegistration(_ registration: CHRegistrationResult, _ sesameToken: Data, _ result: @escaping CHResult<CHEmpty>) {
        guard let signature = Data(base64Encoded: registration.signature),
              let serverToken = Data(base64Encoded: registration.token),
              let sesamePublicKey = Data(base64Encoded: registration.publicKey),
              let sharedSecret = try? appKeyPair.ecdh(remotePublicKey: sesamePublicKey.bytes) else {
            failRegistration(NSError.parseError, result)
            return
        }
        let sessionToken = serverToken + sesameToken
        let registerKey = CC.CMAC.AESCMAC(sessionToken, key: Data(sharedSecret[0..<16]))
        let ownerKey = CC.CMAC.AESCMAC(Data("owner_key".bytes), key: registerKey)
        cipher = Sesame2BleCipher(sessionKey: CC.CMAC.AESCMAC(sessionToken, key: registerKey), sessionToken: sessionToken)

        let payload = signature + Data(appKeyPair.publicKey) + serverToken
        sendCommand(.init(.create, .registration, payload), isCipher: .plaintext) { response in
            guard response.cmdResultCode == .success else {
                self.rejectRegistration(response.cmdResultCode, result)
                return
            }
            let deviceKey = CHDeviceKey(
                deviceUUID: self.deviceId,
                deviceModel: self.productModel.deviceModel(),
                historyTag: Data(),
                keyIndex: "0000",
                secretKey: ownerKey.toHexString(),
                sesame2PublicKey: sesamePublicKey.toHexString()
            )
            self.sesame2KeyData = deviceKey
            self.isRegistered = true
            CHBleSupport.keys.save(deviceKey)
            self.registrationCompletion = {
                self.sendCurrentTime { _ in
                    self.deviceStatus = self.registeredStatus
                    result(.success(CHResultStateNetworks(input: CHEmpty())))
                }
            }
        }
    }
}
