//
//  CHFingerPrintCapableExtension.swift
//  SesameSDK
//
//  Created by wuying on 2025/4/1.
//  Copyright © 2025 CandyHouse. All rights reserved.
//
import Foundation
extension CHFingerPrintCapable where Self: CHFingerPrintHost {
    func fingerPrints( result: @escaping (CHResult<CHEmpty>)) {
        if (!self.isBleAvailable(result)) { return }
        sendCommand(.init(.SSM_OS3_FINGERPRINT_GET), isCipher: .ciphertext) { response in
            if response.cmdResultCode == .success {
                result(.success(CHResultStateNetworks(input: CHEmpty())))
            } else {
                result(.failure(self.errorFromResultCode(response.cmdResultCode)))
            }
        }
    }
    
    func fingerPrintDelete(ID: String, result: @escaping (CHResult<CHEmpty>)) {
        if (!self.isBleAvailable(result)) { return }
        sendCommand(.init(.SSM_OS3_FINGERPRINT_DELETE,ID.hexStringtoData()), isCipher: .ciphertext) { response in
            if response.cmdResultCode == .success {
                result(.success(CHResultStateNetworks(input: CHEmpty())))
            } else {
                result(.failure(self.errorFromResultCode(response.cmdResultCode)))
            }
        }
    }
    
    func fingerPrintsChange(ID: String, hexName: String, result: @escaping (CHResult<CHEmpty>) ) { //改名稱
        if (!self.isBleAvailable(result)) { return }
        
        let idData = ID.hexStringtoData()
        L.d("idData???=>", idData)
        let payload = Data([UInt8(idData.count)]) + idData + hexName.hexStringtoData()
        L.d("TouchDevice payload =>",payload.toHexLog())
        sendCommand(.init(.SSM_OS3_FINGERPRINT_CHANGE, payload), isCipher: .ciphertext) { response in
            if response.cmdResultCode == .success {
                L.d("[TouchDevice][fingerPrintsChange][ok]")
                result(.success(CHResultStateNetworks(input: CHEmpty())))
            } else {
                result(.failure(self.errorFromResultCode(response.cmdResultCode)))
            }
        }
    }
    
    func fingerPrintModeGet(result: @escaping (CHResult<UInt8>)) {
        if (!self.isBleAvailable(result)) { return }
        
        sendCommand(.init(.SSM_OS3_FINGERPRINT_MODE_GET), isCipher: .ciphertext) { response in
            if response.cmdResultCode == .success, let mode = response.data.first {
                L.d("[TouchDevice][fingerPrintModeGet]",mode)
                result(.success(CHResultStateNetworks(input: mode)))
            } else {
                result(.failure(self.errorFromResultCode(response.cmdResultCode)))
            }
        }
    }
    
    func fingerPrintModeSet(mode: UInt8, result: @escaping (CHResult<CHEmpty>)) {
        if (!self.isBleAvailable(result)) { return }
        
        sendCommand(.init(.SSM_OS3_FINGERPRINT_MODE_SET,Data([mode])), isCipher: .ciphertext) { response in
            if response.cmdResultCode == .success {
                result(.success(CHResultStateNetworks(input: CHEmpty())))
            } else {
                result(.failure(self.errorFromResultCode(response.cmdResultCode)))
            }
        }
    }
    
    func registerEventDelegate(_ delegate: CHFingerPrintDelegate) {
        CHFingerPrintEventHandlers.registerHandlers(for: self)
        registerProtocolDelegate(delegate, for: CHFingerPrintDelegate.self)
    }
    
    func unregisterEventDelegate(_ delegate: CHFingerPrintDelegate) {
        unregisterProtocolDelegate(delegate, for: CHFingerPrintDelegate.self)
    }
    
}
