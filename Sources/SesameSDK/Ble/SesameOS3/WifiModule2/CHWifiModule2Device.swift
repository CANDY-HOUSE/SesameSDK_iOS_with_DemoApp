//
//  CHWifiModule2Device.swift
//  SesameSDK
//
//  Created by Wayne Hsiao on 2020/8/10.
//  Copyright © 2020 CandyHouse. All rights reserved.
//

import Foundation
import CoreBluetooth

final class CHWifiModule2Device: CHBaseDevice, CHWifiModule2, CHDeviceUtil {
    func login(token: String? = nil) {
        guard let wifiModule2Token = wifiModule2Token,
              let secretKeyData = sesame2KeyData?.secretKey.hexStringtoData() else {
            return
        }
        deviceStatus = .bleLogining()
        self.cipher = SesameOS3BleCipher(sessionKey: secretKeyData,  sessionToken: wifiModule2Token)
        sendCommand(.init(.loginWM2, CC.CMAC.AESCMAC(wifiModule2Token, key: secretKeyData)), isCipher: .plaintext) { response in
            // 登录失败就断开，等下一条广播重连。
            if response.cmdResultCode != .success {
                self.link?.close()
            }
        }
    }

    var sesame2Keys = [String: String]() {
        didSet {
            (self.delegate as? CHWifiModule2Delegate)?.onSesame2KeysChanged(device: self, sesame2keys: sesame2Keys)
        }
    }
    
    var cipher: SesameOS3BleCipher?

    var mechSetting: CHWifiModule2MechSettings? = CHWifiModule2MechSettings()

    var wifiModule2Token: Data?

    override var linkSpec: BleLink.Spec {
        .init(
            service: CBUUID(string: "1B7E8251-2877-41C3-B46E-CF057C562524"),
            write: CBUUID(string: "ACA0EF7C-EEAA-48AD-9508-19A6CEF6B356"),
            notify: CBUUID(string: "8AC32D3f-5CB9-4D44-BEC2-EE689169F626")
        )
    }

    // 固件设置 SSID 失败时，回包的指令码写成了设置密码，只能按发送顺序对应回包，所以一次只发一条。
    let commands = BleCommands<WifiModule2CmdResponsePayload>(serial: true)

    override func onLinkEnded() {
        cipher = nil
        wifiModule2Token = nil
        commands.failAll()
    }

    override func onLinkSegment(_ type: SesameBleSegmentType, _ data: Data) {
        if type == .plaintext {
            parseNotifyPayload(data)
        } else if type == .ciphertext, let cipher {
            parseNotifyPayload(cipher.decrypt(data))
        }
    }

    /// 每条指令都会回调一次：设备回包，或没能发出、超时、断线时结果码为 unknown 的回包。
    func sendCommand(_ payload:WifiModule2Payload,
                     isCipher: SesameBleSegmentType = .ciphertext,
                     onResponse: WifiModule2ResponseCallback? = nil) {
        BleQueue.post {
            let failure = WifiModule2CmdResponsePayload(Data([payload.actionCode.rawValue, SesameResultCode.unknown.rawValue]))!
            guard let link = self.link, link.isOpen else {
                onResponse?(failure)
                return
            }
            self.commands.submit(payload.actionCode.rawValue, send: {
                // 加密带计数器，必须在真正发出时才加密，顺序才和设备一致。
                guard isCipher == .ciphertext else { return link.send(.plaintext, payload.toDataWithHeader()) }
                guard let cipher = self.cipher, let message = try? payload.toDataWithHeader(withCipher: cipher) else { return false }
                return link.send(.ciphertext, message)
            }) { onResponse?($0 ?? failure) }
        }
    }

    var advertisement: BleAdv? {
        didSet{
            guard let advertisement = advertisement  else {
                deviceStatus = .noBleSignal()
                return
            }
            setAdv(advertisement)

            if deviceStatus == .noBleSignal() || deviceStatus == .busy() {
                if advertisement.isConnectable == true {
                    deviceStatus = .receivedBle()
                } else {
                    deviceStatus = .busy()
                }
            } else if deviceStatus == .bleConnecting() {
                if advertisement.isConnectable == false {
                    deviceStatus = .busy()
                }
            }
        }
    }
    
    // MARK: - getVersionTag
    func getVersionTag(result: @escaping CHResult<String>) {
        if !self.isBleAvailable(result) { return }
        
        sendCommand(.init(.versionTag), isCipher: .plaintext) { response in
            if response.cmdResultCode == .success {
                let versionTag = String(data: response.data, encoding: .utf8) ?? ""
                result(.success(.init(input: versionTag)))
                CHBleSupport.host.postFirmwareVersion(deviceId: self.deviceId, versionTag: versionTag) { _ in }
            } else {
                result(.failure(NSError.getVersionTagFailed))
            }
        }
    }
}

extension CHWifiModule2Device {
    // MARK: - insertSesame2 (ss5 + ss5 pro insertSesame)
    func insertSesame(_ device: CHDevice, result: @escaping CHResult<CHEmpty>) {
        L.d("[wm2]添加ssm")
        if (!self.isBleAvailable(result)) { return }
        guard let keyData = device.getKey() else {
            return
        }
        
        let noDashUUID = device.deviceId.uuidString.replacingOccurrences(of: "-", with: "", options: [], range: nil)
        var base64Key = noDashUUID.hexStringtoData().base64EncodedString()
        base64Key = base64Key.replacingOccurrences(of: "=", with: "", options: [], range: nil)
        let sesame2IR = base64Key.data(using: .utf8)!


        var publicKeyData:Data
        if( keyData.deviceModel == "sesame_5" || keyData.deviceModel == "sesame_5_pro" || keyData.deviceModel == "sesame_5_us"){
            publicKeyData = "41B6D190EBBC1E9FA49E62710D80092784E998649FCA150419D2C70C6573BCA4666481EA47FDD755BB0761AB95EF95C9BD24016D54B14606EB5835541E45F27E".hexStringtoData()
        }else{
            L.d("添加ss5 pro 錯誤！")
            publicKeyData = keyData.sesame2PublicKey.hexStringtoData()
        }
        let secretKeyData = keyData.secretKey.hexStringtoData()
        let deviceId = device.deviceId.uuidString.uppercased().data(using: .utf8)!
        let allKey = sesame2IR + publicKeyData + secretKeyData + deviceId

        sendCommand(.init(.addSesame2, allKey)) { response in
            if response.cmdResultCode == .success {
                result(.success(.init(input: CHEmpty())))
            } else {
                result(.failure(self.errorFromResultCode(response.cmdResultCode)))
            }
        }
    }
    
    // MARK: - dropSesame2
    func removeSesame(tag: String, result: @escaping CHResult<CHEmpty>) {
        if (!self.isBleAvailable(result)) { return }
        sendCommand(.init(.deleteSesame2, tag.data(using: .utf8))) { cmdResult in
            if cmdResult.cmdResultCode == .success {
                result(.success(.init(input: CHEmpty())))
            } else {
                result(.failure(self.errorFromResultCode(cmdResult.cmdResultCode)))
            }
        }
    }
    
    // MARK: - setWifiSSID
    func setWifiSSID(_ ssid: String, result: @escaping (CHResult<CHEmpty>)) {
        if (!self.isBleAvailable(result)) { return }
        sendCommand(.init(.updateWifiSSID, ssid.data(using: .utf8))) { response in
            result(.success(.init(input: CHEmpty())))
        }
    }
    
    // MARK: - setWifiPassword
    func setWifiPassword(_ password: String, result: @escaping (CHResult<CHEmpty>)) {
        if (!self.isBleAvailable(result)) { return }
        sendCommand(.init(.updateWifiPassword, password.data(using: .utf8))) { response in
            result(.success(.init(input: CHEmpty())))
        }
    }
    
    // MARK: - connectWifi
    func connectWifi(result: @escaping (CHResult<CHEmpty>)) {
        if (!self.isBleAvailable(result)) { return }
        let poolId = CHBleSupport.gatewayTenantId
        var register_company = poolId.replacingOccurrences(of: ":", with: "")
        register_company = register_company.replacingOccurrences(of: "-", with: "")
        let shodowName = "\(deviceId.uuidString.split(separator: "-").last!)"
        register_company += ":\(shodowName)"
        sendCommand(.init(.connectWifi, register_company.data(using: .utf8))) { response in
            result(.success(.init(input: .init())))
        }
    }
    
    func updateFirmware(result: @escaping CHResult<CBPeripheral?>) {
        if (!self.isBleAvailable(result)) { return }
        sendCommand(.init(.openOTAServer)) { response in
            if response.cmdResultCode == .success {
                result(.success(.init(input: nil)))
            } else {
                result(.failure(self.errorFromResultCode(response.cmdResultCode)))
            }
        }
    }
    
    func scanWifiSSID(result: @escaping CHResult<CHEmpty>) {
        if (!self.isBleAvailable(result)) { return }
        sendCommand(.init(.scanWifiSSID)) { response in
            result(.success(.init(input: CHEmpty())))
        }
    }

}
