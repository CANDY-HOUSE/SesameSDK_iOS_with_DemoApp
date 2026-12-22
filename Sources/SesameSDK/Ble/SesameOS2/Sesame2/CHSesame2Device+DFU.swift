//
//  CHSesame2Device+DFU.swift
//  SesameSDK
//
//  Created by tse on 2020/7/25.
//  Copyright © 2020 CandyHouse. All rights reserved.
//

import CoreBluetooth

extension CHSesame2Device {
    public func updateFirmware(result: @escaping CHResult<CBPeripheral?>) {
        if(deviceStatus == .dfumode()){
            result(.success(CHResultStateBLE(input: self.peripheral)))
        }else if(isRegistered){
            if(!isBleAvailable(result)){return}
            var dfuConfi = Sesame2DFUConfiguration(enabled: true)
            let payload = Sesame2Payload(.update, .enableDFU, dfuConfi.toData())
            
            sendCommand(payload) { responsePayload in
                if responsePayload.cmdResultCode == .success {
                    result(.success(CHResultStateBLE(input: self.peripheral)))
                } else {
                    result(.failure(self.errorFromResultCode(responsePayload.cmdResultCode)))
                }
            }
        } else {
            var dfuConfi = Sesame2DFUConfiguration(enabled: true)
            let payload = Sesame2Payload(.update, .enableDFU, dfuConfi.toData())
            
            sendCommand(payload, isCipher: .plaintext) { responsePayload in
                if responsePayload.cmdResultCode == .success {
                    result(.success(CHResultStateBLE(input: self.peripheral)))
                } else {
                    result(.failure(self.errorFromResultCode(responsePayload.cmdResultCode)))
                }
            }
        }
    }

    public func getVersionTag(result: @escaping (CHResult<String>))  {
        if(!isBleAvailable(result)){ return }
        sendCommand(.init(.read, .versionTag)) { (payload) in
            guard payload.cmdResultCode == .success else {
                result(.failure(self.errorFromResultCode(payload.cmdResultCode)))
                return
            }
            guard let tag = Sesame2VersionTag.fromData(payload.data) else {
                result(.failure(NSError.parseError))
                return
            }
            result(.success(CHResultStateNetworks(input: tag.gitRevision)))
            CHBleSupport.host.postFirmwareVersion(deviceId: self.deviceId, versionTag: tag.gitRevision) { _ in }
        }
    }
}
