//
//  CHFaceCapableExtension.swift
//  SesameSDK
//
//  Created by wuying on 2025/4/1.
//  Copyright © 2025 CandyHouse. All rights reserved.
//
import Foundation
extension CHFaceCapable where Self: CHSesameBiometricDeviceImpl {
    
    func faces(result: @escaping (CHResult<CHEmpty>)) {
        if (!self.isBleAvailable(result)) { return }
        
        sendCommand(.init(.SSM_OS3_FACE_GET)) { response in
            if response.cmdResultCode == .success {
                L.d("SSM_OS3_PASSCODE_GET ok")
                result(.success(CHResultStateNetworks(input: CHEmpty())))
            } else {
                result(.failure(self.errorFromResultCode(response.cmdResultCode)))
            }
        }
    }
    
    func faceDelete(ID: String, result: @escaping (CHResult<CHEmpty>)) {
        if (!self.isBleAvailable(result)) { return }
        
        sendCommand(.init(.SSM_OS3_FACE_DELETE,ID.hexStringtoData())) { response in
            if response.cmdResultCode == .success {
                result(.success(CHResultStateNetworks(input: CHEmpty())))
            } else {
                result(.failure(self.errorFromResultCode(response.cmdResultCode)))
            }
        }
    }
    
    func faceModeGet(result: @escaping (CHResult<UInt8>)) {
        if (!self.isBleAvailable(result)) { return }
        
        sendCommand(.init(.SSM_OS3_FACE_MODE_GET)) { response in
            if response.cmdResultCode == .success, let mode = response.data.first {
                result(.success(CHResultStateNetworks(input: mode)))
            } else {
                result(.failure(self.errorFromResultCode(response.cmdResultCode)))
            }
        }
    }
    
    func faceModeSet(mode: UInt8, result: @escaping (CHResult<CHEmpty>)) {
        if (!self.isBleAvailable(result)) { return }
        
        sendCommand(.init(.SSM_OS3_FACE_MODE_SET,Data([mode]))) { response in
            if response.cmdResultCode == .success {
                result(.success(CHResultStateNetworks(input: CHEmpty())))
            } else {
                result(.failure(self.errorFromResultCode(response.cmdResultCode)))
            }
        }
    }
    
    func registerEventDelegate(_ delegate: CHFaceDelegate) {
        CHFaceEventHandlers.registerHandlers(for: self)
        registerProtocolDelegate(delegate, for: CHFaceDelegate.self)
    }
    
    func unregisterEventDelegate(_ delegate: CHFaceDelegate) {
        unregisterProtocolDelegate(delegate, for: CHFaceDelegate.self)
    }
    
}
