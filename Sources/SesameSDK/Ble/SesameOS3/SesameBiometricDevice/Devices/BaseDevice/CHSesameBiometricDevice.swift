//
//  CHSesameBiometricDevice.swift
//  SesameSDK
//
//  Created by frey Mac on 2026/4/3.
//  Copyright © 2026 CandyHouse. All rights reserved.
//

public enum BiometricCapability: CaseIterable {
    case card
    case fingerPrint
    case passCode
    case palm
    case face
}

public protocol CHSesameBiometricDevice:
    CHDevice,
    CHSesameConnector,
    CHRemoteNanoCapable {

    var supportedCapabilities: Set<BiometricCapability> { get }

    var sesame2Keys: [String: String] { get set }
    var triggerDelaySetting: CHRemoteBaseTriggerSettings? { get set }
}
