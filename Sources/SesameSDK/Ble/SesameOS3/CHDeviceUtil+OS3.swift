//
//  CHDeviceUtil+OS3.swift
//  SesameSDK
//
//  Created by eddy on 2023/12/25.
//  Copyright © 2023 CandyHouse. All rights reserved.
//

import Foundation
import CoreBluetooth

// os3下的通用工具集合
extension CHDeviceUtil where Self: CHSesameOS3 & CHDevice {
    
    /// 登录
    /// - Parameter token: 用戶token
    func login(token: String? = nil) {
        guard let sesame2KeyData = sesame2KeyData, let sessionToken = mSesameToken else { return }
        self.deviceStatus = .bleLogining()
        let sessionAuth: Data = token?.hexStringtoData() ?? CC.CMAC.AESCMAC(sessionToken, key: sesame2KeyData.secretKey.hexStringtoData())
        self.cipher = SesameOS3BleCipher(sessionKey: sessionAuth,sessionToken:("00"+sessionToken.toHexString()).hexStringtoData())
        sendCommand(.init(.login, sessionAuth[0...3]), isCipher: .plaintext) { [weak self] res in
            guard let self = self else { return }
            self.handleLoginReceived(res)
        }
    }
    
    /// 處理登陸結果需要歷史紀錄時才需要同步時間
    /// - Parameter res: response
    func handleLoginReceived(_ res: SesameOS3CmdResponsePayload) {
        guard res.cmdResultCode == .success else {
            L.d("[os3][login] failed", res.cmdResultCode.plainName)
            // 登录失败就断开，等下一条广播重连；不断开会一直停在「登录中」占着设备。
            link?.close()
            return
        }
        // 锁类设备收到 mechStatus 推送才算登录完成。
        guard self is CHSesameOS3LockBase else {
            deviceStatus = .unlocked()
            return
        }
        guard let _ = self as? CHSesame5, let time = Sesame5Time.fromData(res.data)?.time else { return }
        let sesameTime = Date(timeIntervalSince1970: TimeInterval(time))
        let timeErrorInterval = sesameTime.timeIntervalSince1970 - Date().timeIntervalSince1970
        if abs(timeErrorInterval) > 3 {
            var timestamp: UInt32 = UInt32(Date().timeIntervalSince1970)
            let timestampData = Data(bytes: &timestamp,count: MemoryLayout.size(ofValue: timestamp))
            self.sendCommand(.init(.time,timestampData)) { res in
                L.d("[os3][cmd]", timeErrorInterval,res.cmdResultCode.plainName)
            }
        }
    }
    
    /// 更新固件
    /// - Parameter result: 返回 peripheral
    func updateFirmware(result: @escaping CHResult<CBPeripheral?>) {
        result(.success(CHResultStateBLE(input: self.peripheral)))
    }
    
    /// 獲取固件當前版本號
    /// - Parameter result: 版本號
    func getVersionTag(result: @escaping (CHResult<String>))  {
        if(!isBleAvailable(result)){return}
        sendCommand(.init(.versionTag)) { (response) in
            if response.cmdResultCode == .success {
                let versionTag = String(data: response.data, encoding: .utf8) ?? ""
                result(.success(CHResultStateNetworks(input: versionTag)))
                CHBleSupport.host.postFirmwareVersion(deviceId: self.deviceId, versionTag: versionTag) { _ in }
            } else {
                result(.failure(self.errorFromResultCode(response.cmdResultCode)))
            }
        }
    }
    
}
