//
//  BleCommands.swift
//  SesameSDK
//
//  Copyright © 2026 CandyHouse. All rights reserved.
//

import Foundation

/// 一条连接上的指令表。每条指令只回一次：设备的回包，或超时、发不出、断线时的 nil。
/// 同一指令码同时只有一条在途，后来的排队；serial 时所有指令共用一条在途（回包按顺序对应请求）。
/// 只在蓝牙队列上调用。
final class BleCommands<R> {
    typealias Schedule = (TimeInterval, @escaping () -> Void) -> () -> Void

    private final class Entry {
        let key: UInt8
        let send: () -> Bool
        let done: (R?) -> Void
        var cancel: () -> Void = {}

        init(_ key: UInt8, _ send: @escaping () -> Bool, _ done: @escaping (R?) -> Void) {
            self.key = key
            self.send = send
            self.done = done
        }
    }

    private let serial: Bool
    private let timeout: TimeInterval
    private let schedule: Schedule
    private var waiting: [Entry] = []
    private var inFlight: [Entry] = []

    init(serial: Bool, timeout: TimeInterval = 30, schedule: @escaping Schedule = BleQueue.schedule) {
        self.serial = serial
        self.timeout = timeout
        self.schedule = schedule
    }

    /// send 返回 false 表示没能发出，这条指令立即以 nil 结束。
    func submit(_ key: UInt8, send: @escaping () -> Bool, done: @escaping (R?) -> Void) {
        waiting.append(Entry(key, send, done))
        pump()
    }

    /// 交给在途的指令；没有对应的在途指令时返回 false。
    @discardableResult
    func resolve(_ key: UInt8, _ result: R) -> Bool {
        guard let index = serial ? inFlight.indices.first : inFlight.firstIndex(where: { $0.key == key }) else { return false }
        complete(inFlight.remove(at: index), result)
        pump()
        return true
    }

    func failAll() {
        let all = inFlight + waiting
        inFlight.removeAll()
        waiting.removeAll()
        all.forEach { complete($0, nil) }
    }

    private func pump() {
        while let index = waiting.firstIndex(where: { entry in serial ? inFlight.isEmpty : !inFlight.contains { $0.key == entry.key } }) {
            let next = waiting.remove(at: index)
            inFlight.append(next)
            next.cancel = schedule(timeout) { [weak self] in
                self?.expire(next)
            }
            if !next.send() {
                expire(next)
            }
        }
    }

    private func expire(_ entry: Entry) {
        guard let index = inFlight.firstIndex(where: { $0 === entry }) else { return }
        inFlight.remove(at: index)
        complete(entry, nil)
        pump()
    }

    private func complete(_ entry: Entry, _ result: R?) {
        entry.cancel()
        entry.cancel = {}
        entry.done(result)
    }
}
