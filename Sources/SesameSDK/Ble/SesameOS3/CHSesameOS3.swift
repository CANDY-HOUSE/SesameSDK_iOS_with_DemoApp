//
//  CHSesameOS3.swift
//  SesameSDK
//  Created by tse on 2023/5/15.
//  Copyright © 2023 CandyHouse. All rights reserved.
//

import Foundation

class CHSesameOS3: CHBaseDevice {
    func onGattSesamePublish(_ payload: SesameOS3PublishPayload) {
        let itemCode = payload.itemCode
        let data = payload.payload
        if(itemCode == .initalization){
            self.mSesameToken = data
            if self.isRegistered {
                if isGuestKey {
                    loginWithServerSign(token: mSesameToken!.toHexString())
                } else if deviceStatus == .waitingGatt() {
                    (self as! CHDeviceUtil).login(token: nil)
                }
            } else {
                deviceStatus = .readyToRegister()
            }
        }
    }

    var registeredStatus: CHDeviceStatus { .unlocked() }

    /// 从注册回包取出设备公钥，算出设备密钥。锁类设备的回包里公钥前面还有状态，由子类处理。
    func registrationSecret(from data: Data) throws -> Data {
        guard data.count >= 64 else { throw NSError.parseError }
        return try deviceSecret(publicKey: data[0...63])
    }

    func deviceSecret(publicKey: Data) throws -> Data {
        Data(try appKeyPair.ecdh(remotePublicKey: publicKey.bytes)[0..<16])
    }

    func register(result: @escaping CHResult<CHEmpty>) {
        guard deviceStatus == .readyToRegister(), let sessionToken = mSesameToken else {
            result(.failure(NSError.deviceStatusNotReadyToRegister))
            return
        }
        deviceStatus = .registering()
        CHBleSupport.host.registerOs3(deviceId: deviceId, productType: Int(productModel.rawValue), publicKey: sessionToken.toHexString()) { response in
            BleQueue.post {
                switch response {
                case .success(_):
                    self.sendRegistration(sessionToken, result)
                case .failure(let error):
                    self.failRegistration(error, result)
                }
            }
        }
    }

    private func sendRegistration(_ sessionToken: Data, _ result: @escaping CHResult<CHEmpty>) {
        var timestamp: UInt32 = UInt32(Date().timeIntervalSince1970)
        let timestampData = Data(bytes: &timestamp, count: MemoryLayout.size(ofValue: timestamp))
        sendCommand(.init(.registration, Data(appKeyPair.publicKey) + timestampData), isCipher: .plaintext) { response in
            let secret: Data
            do {
                guard response.cmdResultCode == .success else { throw response.cmdResultCode }
                secret = try self.registrationSecret(from: response.data)
            } catch {
                self.rejectRegistration(error, result)
                return
            }
            self.cipher = SesameOS3BleCipher(
                sessionKey: CC.CMAC.AESCMAC(sessionToken, key: secret),
                sessionToken: ("00" + sessionToken.toHexString()).hexStringtoData()
            )
            let key = CHDeviceKey(
                deviceUUID: self.deviceId,
                deviceModel: self.productModel.deviceModel(),
                historyTag: nil,
                keyIndex: "0000",
                secretKey: secret.toHexString(),
                sesame2PublicKey: sessionToken.toHexString()
            )
            self.sesame2KeyData = key
            self.isRegistered = true
            CHBleSupport.keys.save(key)
            self.deviceStatus = self.registeredStatus
            result(.success(CHResultStateNetworks(input: CHEmpty())))
        }
    }

    var mSesameToken: Data?
    var cipher: SesameOS3BleCipher?
    private let commands = BleCommands<SesameOS3CmdResponsePayload>(serial: false)

    override func onLinkEnded() {
        cipher = nil
        mSesameToken = nil
        commands.failAll()
    }

    override func onLinkSegment(_ type: SesameBleSegmentType, _ data: Data) {
        guard type == .ciphertext else {
            parseNotifyPayload(data)
            return
        }
        guard let cipher else { return }
        parseNotifyPayload(cipher.decrypt(data))
    }

    /// 每条指令都会回调一次：设备回包，或没能发出、超时、断线时结果码为 unknown 的回包。
    func sendCommand(_ payload:SesameOS3Payload,
                     isCipher: SesameBleSegmentType = .ciphertext,
                     onResponse: @escaping SesameOS3ResponseCallback) {
        BleQueue.post {
            let failure = SesameOS3CmdResponsePayload(Data([payload.itemCode.rawValue, SesameResultCode.unknown.rawValue]))!
            guard let link = self.link, link.isOpen else {
                onResponse(failure)
                return
            }
            self.commands.submit(payload.itemCode.rawValue, send: {
                // 加密带计数器，必须在真正发出时才加密，顺序才和设备一致。
                guard isCipher == .ciphertext else { return link.send(isCipher, payload.toDataWithHeader()) }
                guard let cipher = self.cipher else { return false }
                return link.send(isCipher, cipher.encrypt(payload.toDataWithHeader()))
            }) { onResponse($0 ?? failure) }
        }
    }

    func parseNotifyPayload(_ data: Data) {
        let notify = Sesame2NotifyPayload(data: data)
        if notify.opCode == .publish, let pubPayload = SesameOS3PublishPayload(data: notify.payload) {
            onGattSesamePublish(pubPayload)
        } else if notify.opCode == .response, let respPayload = SesameOS3CmdResponsePayload(notify.payload) {
            commands.resolve(respPayload.cmdItCode.rawValue, respPayload)
        }
    }
}
