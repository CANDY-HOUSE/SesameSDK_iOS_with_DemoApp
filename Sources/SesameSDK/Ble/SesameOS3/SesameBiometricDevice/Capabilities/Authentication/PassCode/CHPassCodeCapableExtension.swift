//
//  CHPassCodeCapable.swift
//  SesameSDK
//
//  Created by wuying on 2025/4/1.
//  Copyright © 2025 CandyHouse. All rights reserved.
//
import Foundation
extension CHPassCodeCapable where Self: CHSesameBiometricDeviceImpl {
    
    func passCodes(result: @escaping (CHResult<CHEmpty>)) {
        if (!self.isBleAvailable(result)) { return }

        sendCommand(.init(.SSM_OS3_PASSCODE_GET)) { response in
            if response.cmdResultCode == .success {
                L.d("SSM_OS3_PASSCODE_GET ok")
                result(.success(CHResultStateNetworks(input: CHEmpty())))
            } else {
                result(.failure(self.errorFromResultCode(response.cmdResultCode)))
            }
        }
    }

    func passCodeDelete(ID: String, result: @escaping (CHResult<CHEmpty>)) {
        if (!self.isBleAvailable(result)) { return }

        sendCommand(.init(.SSM_OS3_PASSCODE_DELETE,ID.hexStringtoData())) { response in
            if response.cmdResultCode == .success {
                result(.success(CHResultStateNetworks(input: CHEmpty())))
            } else {
                result(.failure(self.errorFromResultCode(response.cmdResultCode)))
            }
        }
    }

    func passCodeChange(ID: String, hexName: String, result: @escaping (CHResult<CHEmpty>)) {
        if (!self.isBleAvailable(result)) { return }

        let idData = ID.hexStringtoData()
        let payload = Data([UInt8(idData.count)]) + idData + hexName.hexStringtoData()
        sendCommand(.init(.SSM_OS3_PASSCODE_CHANGE, payload)) { response in
            if response.cmdResultCode == .success {
                result(.success(CHResultStateNetworks(input: CHEmpty())))
            } else {
                result(.failure(self.errorFromResultCode(response.cmdResultCode)))
            }
        }
    }

    func passCodeModeGet(result: @escaping (CHResult<UInt8>)) {
        if (!self.isBleAvailable(result)) { return }

        sendCommand(.init(.SSM_OS3_PASSCODE_MODE_GET)) { response in
            if response.cmdResultCode == .success, let mode = response.data.first {
                result(.success(CHResultStateNetworks(input: mode)))
            } else {
                result(.failure(self.errorFromResultCode(response.cmdResultCode)))
            }
        }
    }

    func passCodeModeSet(mode: UInt8, result: @escaping (CHResult<CHEmpty>)) {
        if (!self.isBleAvailable(result)) { return }

        sendCommand(.init(.SSM_OS3_PASSCODE_MODE_SET,Data([mode]))) { response in
            if response.cmdResultCode == .success {
                result(.success(CHResultStateNetworks(input: CHEmpty())))
            } else {
                result(.failure(self.errorFromResultCode(response.cmdResultCode)))
            }
        }
    }
    
    func registerEventDelegate(_ delegate: CHPassCodeDelegate) {
        CHPassCodeEventHandlers.registerHandlers(for: self)
        registerProtocolDelegate(delegate, for: CHPassCodeDelegate.self)
    }
    
    func unregisterEventDelegate(_ delegate: CHPassCodeDelegate) {
        unregisterProtocolDelegate(delegate, for: CHPassCodeDelegate.self)
    }
    
    func passCodeAdd(id: Data, hexName: String, result: @escaping (CHResult<CHEmpty>)) {
        if (!self.isBleAvailable(result)) { return }
        
        let nameData = hexName.data(using: .utf8) ?? Data()
        // 设备的名称栏位是 20 字节，固件不检查长度，超出会写到栏位之外
        if nameData.count > 20 {
            result(.failure(NSError.credentialNameTooLong))
            return
        }
        
        sendCommand(.init(.SSM_OS3_PASSCODE_ADD,
                          Data([0xF0, 0x00, UInt8(id.count)]) + id + Data(repeating: 0, count: max(0, 16-id.count)) +
                          Data([UInt8(nameData.count)]) + nameData + Data(repeating: 0, count: max(0, 16-nameData.count))
                         )) { response in
            if response.cmdResultCode == .success {
                result(.success(CHResultStateNetworks(input: CHEmpty())))
            } else {
                result(.failure(self.errorFromResultCode(response.cmdResultCode)))
            }
        }
    }
    
    func passCodeBatchAdd(data: Data, progressCallback: ((Int, Int) -> Void)?, result: @escaping (CHResult<CHEmpty>)) {
        sendBatch(.STP_ITEM_CODE_PASSCODES_ADD, data, progress: progressCallback, result: result)
    }
}

extension UInt16 {
    var reversedBytes: Data {
        var value = self.littleEndian // 转换为小端字节序
        return Data(bytes: &value, count: MemoryLayout<UInt16>.size)
    }
}
