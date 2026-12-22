//
//  CHSesameOS2.swift
//  SesameSDK
//
//  Copyright © 2026 CandyHouse. All rights reserved.
//

import Foundation

class CHSesameOS2: CHBaseDevice {
    var cipher: Sesame2BleCipher?
    var mSesameToken: Data?
    let appRandomToken = Data.generateRandomData(count: 4)
    /// 设备确认注册后会紧接着推送 login，带回锁的状态，收到后注册才算完成。这时断线也算完成：密钥已经生效并保存。
    var registrationCompletion: (() -> Void)?
    var registeredStatus: CHDeviceStatus {
        guard let mechStatus else { return .noSettings() }
        return mechStatus.isInLockRange ? .locked() : mechStatus.isInUnlockRange ? .unlocked() : .moved()
    }

    // OS2 的回包不带请求序号，只能按发送顺序对应，所以一次只发一条。
    private let commands = BleCommands<Sesame2CmdResponsePayload>(serial: true)

    func onGattSesamePublish(itemCode: SesameItemCode, data: Data) {
        guard itemCode == .initalization else { return }
        mSesameToken = data
        if isRegistered {
            if isGuestKey {
                guard let token = getToken() else { return }
                loginWithServerSign(token: token)
            } else if deviceStatus == .waitingGatt() {
                (self as! CHDeviceUtil).login(token: nil)
            }
        } else {
            deviceStatus = .readyToRegister()
            sesame2KeyData = nil
        }
    }

    private func getToken() -> String? {
        guard let keyIndex = sesame2KeyData?.keyIndex.hexStringtoData(), let mSesameToken else { return nil }
        let signPayload = keyIndex + appKeyPair.publicKey + appRandomToken + mSesameToken
        return signPayload.toHexString()
    }

    private func completeRegistration() {
        let completion = registrationCompletion
        registrationCompletion = nil
        completion?()
    }

    override func onLinkEnded() {
        cipher = nil
        commands.failAll()
        completeRegistration()
    }

    override func onLinkSegment(_ type: SesameBleSegmentType, _ data: Data) {
        if type == .plaintext {
            parseNotifyPayload(data)
        } else if type == .ciphertext, let cipher {
            do {
                let plaintext = try cipher.decrypt(data)
                parseNotifyPayload(plaintext)
            } catch {
                L.d("解密錯誤 ！！！", error)
            }
        }
    }

    private func parseNotifyPayload(_ data: Data) {
        let notify = Sesame2NotifyPayload(data: data)
        if notify.opCode == .publish, let publishPayload = SesameOS3PublishPayload(data: notify.payload) {
            onGattSesamePublish(itemCode: publishPayload.itemCode, data: publishPayload.payload)
            if publishPayload.itemCode == .login {
                completeRegistration()
            }
        }
        if notify.opCode == .response, let responsePayload = Sesame2CmdResponsePayload(notify.payload) {
            commands.resolve(responsePayload.cmdItCode.rawValue, responsePayload)
        }
    }

    /// 每条指令都会回调一次：设备回包，或没能发出、超时、断线时结果码为 unknown 的回包。
    func sendCommand(_ payload: Sesame2Payload,
                     isCipher: SesameBleSegmentType = .ciphertext,
                     onResponse: Sesame2ResponseCallback? = nil) {
        BleQueue.post {
            let failure = Sesame2CmdResponsePayload(Data([payload.itemCode.rawValue, payload.opCode.rawValue, SesameResultCode.unknown.rawValue]))!
            guard let link = self.link, link.isOpen else {
                onResponse?(failure)
                return
            }
            self.commands.submit(payload.itemCode.rawValue, send: {
                // 加密带计数器，必须在真正发出时才加密，顺序才和设备一致。
                guard isCipher == .ciphertext else { return link.send(.plaintext, payload.toDataWithHeader()) }
                guard let cipher = self.cipher, let message = try? payload.toDataWithHeader(withCipher: cipher) else { return false }
                return link.send(.ciphertext, message)
            }) { onResponse?($0 ?? failure) }
        }
    }

    func sendCurrentTime(_ result: @escaping CHResult<Any>) {
        let date = Date()
        var timestamp: UInt32 = UInt32(date.timeIntervalSince1970)
        let timestampData = Data(bytes: &timestamp,
                                 count: MemoryLayout.size(ofValue: timestamp))
        let cmdPayload = Sesame2Payload(.update, .timeNoSig, timestampData)

        sendCommand(cmdPayload) { (resp) in
            if resp.cmdResultCode == .success {
                result(.success(CHResultStateBLE(input: CHEmpty())))
            } else {
                result(.failure(NSError.syncTimeError))
            }
        }
    }
}
