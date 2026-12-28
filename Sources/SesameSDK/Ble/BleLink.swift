//
//  BleLink.swift
//  SesameSDK
//
//  Copyright © 2026 CandyHouse. All rights reserved.
//

import CoreBluetooth

/// 所有连接、指令表和设备状态都只在这一条队列上改动。CBCentralManager 和 CBPeripheral 的回调也在这里。
enum BleQueue {
    private static let key = DispatchSpecificKey<Void>()

    static let queue: DispatchQueue = {
        let queue = DispatchQueue(label: "CentralManager")
        queue.setSpecific(key: key, value: ())
        return queue
    }()

    static func post(_ block: @escaping () -> Void) {
        if DispatchQueue.getSpecific(key: key) != nil {
            block()
        } else {
            queue.async(execute: block)
        }
    }

    /// 返回的闭包取消这次调度，只在蓝牙队列上调用。
    static func schedule(after seconds: TimeInterval, _ block: @escaping () -> Void) -> () -> Void {
        let item = DispatchWorkItem(block: block)
        queue.asyncAfter(deadline: .now() + seconds, execute: item)
        return { item.cancel() }
    }
}

protocol BleLinkEvents: AnyObject {
    func onLinkDiscovering()
    func onLinkReady()
    func onLinkSegment(_ type: SesameBleSegmentType, _ data: Data)
    func onLinkClosed()
}

/// 一条 GATT 连接：连接、发现服务、订阅、分包收发和收尾都在这里，只在蓝牙队列上调用。
/// 一条连接只在 finish 收尾一次；系统报告断开前，同一台设备不开新连接。
final class BleLink: NSObject, CBPeripheralDelegate {
    struct Spec {
        let service: CBUUID
        let write: CBUUID
        let notify: CBUUID

        static let sesame = Spec(
            service: CBUUID(string: "FD81"),
            write: CBUUID(string: "16860002-A5AE-9856-B6D3-DBB4C676993E"),
            notify: CBUUID(string: "16860003-A5AE-9856-B6D3-DBB4C676993E")
        )
    }

    private static let setupTimeout: TimeInterval = 10
    private static let disconnectTimeout: TimeInterval = 3

    /// 系统还没报告断开的连接。
    private static var links = [UUID: BleLink]()

    let peripheral: CBPeripheral
    private let spec: Spec
    private weak var events: BleLinkEvents?
    private let receiver = SesameBleReceiver()
    private var outbox: [Data] = []
    private var writer: CBCharacteristic?
    private var notifier: CBCharacteristic?
    private var ready = false
    private var closing = false
    private var finished = false

    init(_ peripheral: CBPeripheral, _ spec: Spec, _ events: BleLinkEvents) {
        self.peripheral = peripheral
        self.spec = spec
        self.events = events
    }

    private static var central: CBCentralManager { CHBluetoothCenter.shared.centralManager }

    static func connected(_ peripheral: CBPeripheral) {
        links[peripheral.identifier]?.didConnect()
    }

    /// 系统报告断开或连不上。
    static func disconnected(_ peripheral: CBPeripheral) {
        links.removeValue(forKey: peripheral.identifier)?.finish()
    }

    /// 蓝牙关闭、重置或撤销授权时系统不回调断开，连接一律作废。
    static func disconnectAll() {
        let all = links.values
        links.removeAll()
        all.forEach { $0.finish() }
    }

    func open() {
        guard BleLink.links[peripheral.identifier] == nil else {
            finished = true
            closing = true
            events?.onLinkClosed()
            return
        }
        BleLink.links[peripheral.identifier] = self
        peripheral.delegate = self
        BleLink.central.connect(peripheral, options: nil)
        _ = BleQueue.schedule(after: BleLink.setupTimeout) { [weak self] in
            guard let self, !self.ready else { return }
            self.close()
        }
    }

    /// 连接没在收尾。
    var isOpen: Bool { !closing && !finished }

    /// 返回 false 表示连接已在收尾，没有发出。
    /// 订阅还没确认时先排队：设备在订阅生效时就推送 INITIAL，登录指令可能早于订阅回调。
    func send(_ type: SesameBleSegmentType, _ data: Data) -> Bool {
        guard isOpen else { return false }
        let transmitter = SesameBleTransmiter(type, data)
        while let chunk = transmitter.getChunk() {
            outbox.append(chunk)
        }
        flush()
        return true
    }

    /// 主动断开，已订阅的先关掉通知。
    func close() {
        guard isOpen else { return }
        closing = true
        outbox.removeAll()
        guard BleLink.central.state == .poweredOn, peripheral.state != .disconnected else {
            finish()
            return
        }
        if ready, let notifier {
            peripheral.setNotifyValue(false, for: notifier)
        }
        BleLink.central.cancelPeripheralConnection(peripheral)
        _ = BleQueue.schedule(after: BleLink.disconnectTimeout) { [weak self] in
            self?.finish()
        }
    }

    private func finish() {
        guard !finished else { return }
        finished = true
        closing = true
        ready = false
        outbox.removeAll()
        writer = nil
        notifier = nil
        if BleLink.central.state == .poweredOn, peripheral.state != .disconnected {
            BleLink.central.cancelPeripheralConnection(peripheral)
            _ = BleQueue.schedule(after: BleLink.disconnectTimeout) { self.release() }
        } else {
            release()
        }
        events?.onLinkClosed()
    }

    private func release() {
        if BleLink.links[peripheral.identifier] === self {
            BleLink.links[peripheral.identifier] = nil
        }
    }

    private func flush() {
        guard ready, let writer else { return }
        while !outbox.isEmpty, peripheral.canSendWriteWithoutResponse {
            peripheral.writeValue(outbox.removeFirst(), for: writer, type: .withoutResponse)
        }
    }

    private func didConnect() {
        guard isOpen else { return }
        events?.onLinkDiscovering()
        peripheral.discoverServices([spec.service])
    }

    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        guard isOpen else { return }
        guard error == nil, let service = peripheral.services?.first(where: { $0.uuid == spec.service }) else {
            finish()
            return
        }
        peripheral.discoverCharacteristics([spec.write, spec.notify], for: service)
    }

    func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        guard isOpen else { return }
        let characteristics = service.characteristics ?? []
        // 2022-12 到 2025-02 出厂的固件里，同一个服务下有两个 UUID 相同的写入特征值：前一个是占位（写进去只回确认、不处理），
        // 后一个才有效，所以写入特征值取最后一个。
        guard error == nil,
              let writer = characteristics.last(where: { $0.uuid == spec.write }),
              let notifier = characteristics.first(where: { $0.uuid == spec.notify }) else {
            finish()
            return
        }
        self.writer = writer
        self.notifier = notifier
        peripheral.setNotifyValue(true, for: notifier)
    }

    func peripheral(_ peripheral: CBPeripheral, didUpdateNotificationStateFor characteristic: CBCharacteristic, error: Error?) {
        guard isOpen, characteristic.uuid == spec.notify else { return }
        guard error == nil, characteristic.isNotifying else {
            finish()
            return
        }
        ready = true
        events?.onLinkReady()
        flush()
    }

    func peripheralIsReady(toSendWriteWithoutResponse peripheral: CBPeripheral) {
        flush()
    }

    func peripheral(_ peripheral: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic, error: Error?) {
        guard isOpen, characteristic.uuid == spec.notify, error == nil, let value = characteristic.value else { return }
        guard let segment = receiver.feed(value) else { return }
        events?.onLinkSegment(segment.type, segment.buffer)
    }
}
