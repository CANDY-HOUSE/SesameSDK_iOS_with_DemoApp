//
//  CHCardCapableExtension.swift
//  SesameSDK
//
//  Created by wuying on 2025/4/1.
//  Copyright © 2025 CandyHouse. All rights reserved.
//
import Foundation
extension CHCardCapable where Self: CHSesameBiometricDeviceImpl {
    func cards(result: @escaping (CHResult<CHEmpty>)) {
        if (!self.isBleAvailable(result)) { return }

        sendCommand(.init(.SSM_OS3_CARD_GET)) { response in
            if response.cmdResultCode == .success {
                result(.success(CHResultStateNetworks(input: CHEmpty())))
            } else {
                result(.failure(self.errorFromResultCode(response.cmdResultCode)))
            }
        }
    }

    func cardDelete(ID: String, result: @escaping (CHResult<CHEmpty>)) {
        if (!self.isBleAvailable(result)) { return }

        sendCommand(.init(.SSM_OS3_CARD_DELETE,ID.hexStringtoData())) { response in
            if response.cmdResultCode == .success {
                result(.success(CHResultStateNetworks(input: CHEmpty())))
            } else {
                result(.failure(self.errorFromResultCode(response.cmdResultCode)))
            }
        }
    }

    func cardsChange(ID: String, hexName: String, result: @escaping (CHResult<CHEmpty>)) {
        if (!self.isBleAvailable(result)) { return }

        let idData = ID.hexStringtoData()
        let payload = Data([UInt8(idData.count)]) + idData + hexName.hexStringtoData()
        L.d("TouchDevice",payload.toHexLog())
        sendCommand(.init(.SSM_OS3_CARD_CHANGE, payload)) { response in
            if response.cmdResultCode == .success {
                L.d("[TouchDevice][fingerPrintsChange][ok]")
                result(.success(CHResultStateNetworks(input: CHEmpty())))
            } else {
                result(.failure(self.errorFromResultCode(response.cmdResultCode)))
            }
        }
    }

    func cardsModeGet(result: @escaping (CHResult<UInt8>)) {
        if (!self.isBleAvailable(result)) { return }

        sendCommand(.init(.SSM_OS3_CARD_MODE_GET)) { response in
            if response.cmdResultCode == .success, let mode = response.data.first {
                result(.success(CHResultStateNetworks(input: mode)))
            } else {
                result(.failure(self.errorFromResultCode(response.cmdResultCode)))
            }
        }
    }

    func cardsModeSet(mode: UInt8, result: @escaping (CHResult<CHEmpty>)) {
        if (!self.isBleAvailable(result)) { return }

        sendCommand(.init(.SSM_OS3_CARD_MODE_SET,Data([mode]))) { response in
            if response.cmdResultCode == .success {
                result(.success(CHResultStateNetworks(input: CHEmpty())))
            } else {
                result(.failure(self.errorFromResultCode(response.cmdResultCode)))
            }
        }
    }
    
    func registerEventDelegate(_ delegate: CHCardDelegate) {
        CHCardEventHandlers.registerHandlers(for: self)
        registerProtocolDelegate(delegate, for: CHCardDelegate.self)
    }
    
    func unregisterEventDelegate(_ delegate: CHCardDelegate) {
        unregisterProtocolDelegate(delegate, for: CHCardDelegate.self)
    }
    
    func cardAdd(id: Data, hexName: String, result: @escaping (CHResult<CHEmpty>)) {
        if (!self.isBleAvailable(result)) { return }
        
        let nameData = hexName.data(using: .utf8) ?? Data()
        // 设备的名称栏位是 20 字节，固件不检查长度，超出会写到栏位之外
        if nameData.count > 20 {
            result(.failure(NSError.credentialNameTooLong))
            return
        }
        
        sendCommand(.init(.SSM_OS3_CARD_ADD,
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
    
    func cardBatchAdd(data: Data, progressCallback: ((Int, Int) -> Void)?, result: @escaping (CHResult<CHEmpty>)) {
        sendBatch(.STP_ITEM_CODE_CARDS_ADD, data, progress: progressCallback, result: result)
    }
}
