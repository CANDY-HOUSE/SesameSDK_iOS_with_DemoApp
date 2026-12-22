//
//  Sesame2BleLogin.swift
//  Sesame2SDK
//
//  Created by tse on 2019/09/11.
//  Copyright © 2019 CandyHouse. All rights reserved.
//
import Foundation
extension CHSesame2Device {
    
    func login(token: String? = nil) {
        guard let keyIndex = sesame2KeyData?.keyIndex.hexStringtoData(),
              let userKey = sesame2KeyData?.secretKey.hexStringtoData(),
              let sesame2KeyData = sesame2KeyData,
              sesame2KeyData.sesame2PublicKey != "" else {
            return
        }
        let sesame2PublicKey = sesame2KeyData.sesame2PublicKey.hexStringtoData()
        self.deviceStatus = .bleLogining()
        let sessionToken = appRandomToken + mSesameToken!
        
        let appPublicKey = appKeyPair.publicKey
        
        let signPayload = keyIndex + appPublicKey + sessionToken

        let sessionAuth: Data
        if let token = token {
            sessionAuth = token.hexStringtoData()
        } else {
            sessionAuth = CC.CMAC.AESCMAC(signPayload, key: userKey)
        }

        guard let secret = try? appKeyPair.ecdh(remotePublicKey: sesame2PublicKey.bytes) else {
            disconnect { _ in }
            return
        }
        let sharedSecret = Data(secret)[0...15]
        let sessionKey = CC.CMAC.AESCMAC( sessionToken, key: sharedSecret)

        self.cipher = Sesame2BleCipher(sessionKey: sessionKey,
                                       sessionToken: sessionToken)
        let loginPayload = keyIndex + appPublicKey + appRandomToken + sessionAuth[0...3]
        sendCommand(.init(.sync, .login, loginPayload), isCipher: .plaintext) { res in
            // 登录失败就断开，等下一条广播重连。
            if res.cmdResultCode != .success {
                self.link?.close()
                return
            }
            if res.cmdItCode == .login {

                if let payload = Sesame2LoginResponsePayload.fromData(res.data) {
                    let timeErrorInterval = payload.sesame2TimeFromNowTime()
                    self.mechStatus = payload.mechStatus
                    self.mechSetting = payload.mechSetting
                    self.fwVersion = payload.fwVersion
                    if abs(timeErrorInterval) > 3 {
                        if let fwVersion = self.fwVersion, fwVersion > 0 {
                            self.sendCurrentTime { _ in }
                        }
                    }

                    self.deviceStatus = payload.mechSetting.isConfigured() ?  (payload.mechStatus.isInLockRange ? .locked() : .unlocked()) : .noSettings()
                }
            }
        }
    }
}
