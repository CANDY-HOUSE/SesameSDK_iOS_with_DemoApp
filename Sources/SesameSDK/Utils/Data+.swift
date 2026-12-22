//
//  Data+.swift
//  sesame2-sdk
//
//  Created by tse on 2019/8/6.
//  Copyright © 2019 CandyHouse. All rights reserved.
//

// swiftlint:disable identifier_name

import Foundation


extension Data {
    static func generateRandomData(count: Int) -> Data {
        var data = Data(count: count)
        let ret = data.withUnsafeMutableBytes {
            SecRandomCopyBytes(kSecRandomDefault, count, $0.baseAddress!)
        }
        if ret == errSecSuccess {
            return data
        } else {
            return Data.generateRandomData(count: count)
        }
    }
    
    static func createHistag(_ keyData: Data?) ->Data{
        var tagCount_hisTag = Data()
        let histag = (keyData ?? Data()).prefix(21)
        let tagCount = histag.count
        let ss = 22 - tagCount  - 1// -1 for tagCount need onebyte
        tagCount_hisTag = UInt8(tagCount).data + histag + Data(count: ss)
        return tagCount_hisTag
    }
    
    mutating func toInt8() -> Int8 {
        var enabledBefore: Int8 = 0
        let _ = Swift.withUnsafeMutableBytes(of: &enabledBefore, { self.copyBytes(to: $0)} )
        return enabledBefore
    }
    
    mutating func toUInt8() -> UInt8 {
        var enabledBefore: UInt8 = 0
        let _ = Swift.withUnsafeMutableBytes(of: &enabledBefore, { self.copyBytes(to: $0)} )
        return enabledBefore
    }
    
    mutating func toInt16() -> Int16{
        var enabledBefore: Int16 = 0
        let _ = Swift.withUnsafeMutableBytes(of: &enabledBefore, { self.copyBytes(to: $0)} )
        return enabledBefore
    }
}

extension String {
    var bytes: [UInt8] {
        return data(using: String.Encoding.utf8, allowLossyConversion: true)?.bytes ?? Array(utf8)
    }
    
    func noDashtoUUID() -> UUID? {
        var input = self
        input.insert("-", at: input.index(input.startIndex, offsetBy: 20))
        input.insert("-", at: input.index(input.startIndex, offsetBy: 16))
        input.insert("-", at: input.index(input.startIndex, offsetBy: 12))
        input.insert("-", at: input.index(input.startIndex, offsetBy: 8))
        return UUID(uuidString: input)
    }
    
    func remove(_ char: String) -> String {
        replacingOccurrences(of: char, with: "")
    }
    
    func hexStringtoData() -> Data {
        return Data(hex: self)
    }
}

extension Array {
    init(reserveCapacity: Int) {
        self = []
        self.reserveCapacity(reserveCapacity)
    }
    
}

extension Array where Element == UInt8 {
    init(hex: String) {
        self.init(reserveCapacity: hex.unicodeScalars.lazy.underestimatedCount)
        var buffer: UInt8?
        var skip = hex.hasPrefix("0x") ? 2 : 0
        for char in hex.unicodeScalars.lazy {
            guard skip == 0 else {
                skip -= 1
                continue
            }
            guard char.value >= 48 && char.value <= 102 else {
                removeAll()
                return
            }
            let v: UInt8
            let c: UInt8 = UInt8(char.value)
            switch c {
            case let c where c <= 57:
                v = c - 48
            case let c where c >= 65 && c <= 70:
                v = c - 55
            case let c where c >= 97:
                v = c - 87
            default:
                removeAll()
                return
            }
            if let b = buffer {
                append(b << 4 | v)
                buffer = nil
            } else {
                buffer = v
            }
        }
        if let b = buffer {
            append(b)
        }
    }
    
    func toHexString() -> String {
        return reduce("") { (result, byte) in
            let hexString = String(format: "%02x", byte)
            return result + hexString
        }
    }
    
}


extension Data {
    init(hex: String) {
        self.init([UInt8](hex: hex))
    }
    
    var copyData: Data {
        return Data(Array(self))
    }
    
    var bytes: [UInt8] {
        return Array(self)
    }
    
    func toHexString() -> String {
        return bytes.toHexString()
    }
    func toHexLog() -> String {
        return "\(bytes.toHexString()) [\(self.count)]"
    }
    private func unpackValue<T: FixedWidthInteger>() -> T {
        return self.withUnsafeBytes {
            return $0.baseAddress!.assumingMemoryBound(to: T.self).withMemoryRebound(to: T.self, capacity: 0) {
                return $0.pointee
            }
        }
    }
    
    var uint8: UInt8 {
        return self.unpackValue()
    }
    
    subscript(safeBound safeBound: ClosedRange<Int>) -> Data? {
        let copySelf = self.copyData
        guard safeBound.upperBound < copySelf.count else {
            return nil
        }
        let dataArray = Array(copySelf)
        let dataChunk = dataArray[safeBound.lowerBound...safeBound.upperBound]
        return Data(dataChunk)
    }
}

extension UInt8 {
    var data: Data {
        var int = self
        return Data(bytes: &int, count: MemoryLayout<UInt8>.size)
    }
}

extension Int16 {
    var data: Data {
        var int = self
        return Data(bytes: &int, count: MemoryLayout<Int16>.size)
    }
}

extension Data {
    func divideArray(chunkSize: Int) -> [Data] {
        var result: [Data] = []
        var currentPosition = 0
        
        while currentPosition < self.count {
            let nextPosition = Swift.min(currentPosition + chunkSize, self.count)
            let subdata = self.subdata(in: currentPosition..<nextPosition)
            result.append(subdata)
            
            currentPosition = nextPosition
        }
        
        return result
    }
}

extension Data {
    /// Reads a fixed-layout struct only when enough bytes arrived; BLE payloads come from any nearby device.
    func loadStruct<T>(_ type: T.Type) -> T? {
        guard count >= MemoryLayout<T>.size else { return nil }
        return Data(self).withUnsafeBytes { $0.load(as: T.self) }
    }
}
