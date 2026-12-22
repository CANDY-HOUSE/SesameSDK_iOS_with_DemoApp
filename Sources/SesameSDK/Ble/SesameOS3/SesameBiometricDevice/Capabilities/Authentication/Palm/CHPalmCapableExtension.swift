//
//  CHPalmCapableExtension.swift
//  SesameSDK
//
//  Created by wuying on 2025/4/1.
//  Copyright © 2025 CandyHouse. All rights reserved.
//
import Foundation
extension CHPalmCapable where Self: CHSesameBiometricDeviceImpl{
    
    func palms(result: @escaping (CHResult<CHEmpty>)) {
        if (!self.isBleAvailable(result)) { return }
        
        sendCommand(.init(.SSM_OS3_PALM_GET)) { response in
            if response.cmdResultCode == .success {
                L.d("SSM_OS3_PASSCODE_GET ok")
                result(.success(CHResultStateNetworks(input: CHEmpty())))
            } else {
                result(.failure(self.errorFromResultCode(response.cmdResultCode)))
            }
        }
    }
    
    func palmDelete(ID: String, result: @escaping (CHResult<CHEmpty>)) {
        if (!self.isBleAvailable(result)) { return }
        
        sendCommand(.init(.SSM_OS3_PALM_DELETE,ID.hexStringtoData())) { payload in
            if payload.cmdResultCode == .success {
                result(.success(CHResultStateBLE(input:CHEmpty())))
            } else {
                result(.failure(self.errorFromResultCode(payload.cmdResultCode)))
            }
        }
    }
    
    func palmModeGet(result: @escaping (CHResult<UInt8>)) {
        if (!self.isBleAvailable(result)) { return }
        sendCommand(.init(.SSM_OS3_PALM_MODE_GET)) { response in
            if response.cmdResultCode == .success, let mode = response.data.first {
                result(.success(CHResultStateNetworks(input: mode)))
            } else {
                result(.failure(self.errorFromResultCode(response.cmdResultCode)))
            }
        }
    }
    
    func palmModeSet(mode: UInt8, result: @escaping (CHResult<CHEmpty>)) {
        if (!self.isBleAvailable(result)) { return }
        sendCommand(.init(.SSM_OS3_PALM_MODE_SET,Data([mode]))) { response in
            if response.cmdResultCode == .success {
                result(.success(CHResultStateNetworks(input: CHEmpty())))
            } else {
                result(.failure(self.errorFromResultCode(response.cmdResultCode)))
            }
        }
    }
    
    func registerEventDelegate(_ delegate: CHPalmDelegate) {
        CHPalmEventHandlers.registerHandlers(for: self)
        registerProtocolDelegate(delegate, for: CHPalmDelegate.self)
    }
    
    func unregisterEventDelegate(_ delegate: CHPalmDelegate) {
        unregisterProtocolDelegate(delegate, for: CHPalmDelegate.self)
    }
    
}
