// SPDX-License-Identifier: AGPL-3.0-only
// Adapted from MOTO-HUB YunmoTransport.kt (16b14b8); Copyright (C) 2026 Vincenzo Buonomano and contributors.
import Foundation

final class YunmoConnection: @unchecked Sendable {
    private let condition = NSCondition()
    private var socket: TailingSocket?
    private var closed = false
    private var error: Error?
    private var size: (Int, Int)?
    private var confirmed = false
    private var sent: Int64 = -1
    private var acked: Int64 = -1
    private var lastAck = ProcessInfo.processInfo.systemUptime
    private let kove625X: Bool
    private let allowUnconfirmedMode: Bool
    private let h264: Bool
    private let mirrorMode: Bool
    /// 握手 A0 模式字节：默认 mirrorMode ? 7 : 6；标致 211 JPEG 档传 5（官方简易导航模式）。
    private let modeByte: UInt8
    /// false：官方 YMWifiDataSender 的 JPEG 流控，只靠 TCP 写完成背压，不等仪表 ACK。
    private let ackGated: Bool
    private var rawSize: (Int, Int)?
    private let log: (String) -> Void
    init(kove625X: Bool = false, allowUnconfirmedMode: Bool? = nil, h264: Bool = false, mirrorMode: Bool = false,
         modeByte: UInt8? = nil, ackGated: Bool = true, log: @escaping (String) -> Void) {
        self.kove625X = kove625X
        self.allowUnconfirmedMode = allowUnconfirmedMode ?? kove625X
        self.h264 = h264
        self.mirrorMode = mirrorMode
        self.modeByte = modeByte ?? (mirrorMode ? 7 : 6)
        self.ackGated = ackGated
        self.log = log
    }
    /// 仪表 0x32 上报的原始宽高（不做偶数取整，例如标致 211 为 800×425）。
    var reportedRawSize: (Int, Int)? { condition.lock(); defer { condition.unlock() }; return rawSize }
    func start(local: String, target: String, port: UInt16 = 8200) throws -> (Int, Int) {
        let sock = try TailingSocket.create()
        condition.lock()
        if closed { condition.unlock(); sock.close(); throw TailingError.closed }
        socket = sock; condition.unlock()
        do {
            log("Yunmo TCP connect \(local) → \(target):\(port)")
            try sock.connect(localIP: local, remoteIP: target, port: port)
            log(String(format: "Yunmo TCP connected; requesting canvas B0 and display A0/%02X", modeByte))
            DispatchQueue.global(qos: .userInitiated).async { [self] in receive(sock) }
            try sock.write(YunmoProtocol.simple(0xb0, Data([1, 0, 1])))
            // The dash may report dimensions only after the display mode has been requested.
            for _ in 0..<3 {
                try sock.write(YunmoProtocol.simple(0xa0, Data([modeByte])))
                condition.lock()
                let deadline = Date().addingTimeInterval(2)
                while !closed && error == nil && !confirmed { if !condition.wait(until: deadline) { break } }
                let done = confirmed
                condition.unlock()
                if done { break }
            }
            condition.lock(); defer { condition.unlock() }
            let deadline = Date().addingTimeInterval(3)
            while !closed && error == nil && size == nil { if !condition.wait(until: deadline) { break } }
            try checkLocked()
            log("Yunmo handshake state modeConfirmed=\(confirmed) dimensions=\(size.map { "\($0.0)×\($0.1)" } ?? "missing")")
            guard let size, confirmed || allowUnconfirmedMode else {
                throw TailingError.timeout("Yunmo 仪表未确认显示模式或尺寸，请确认仪表处于互联页面")
            }
            if !confirmed {
                log("Yunmo 未收到显示模式确认，按仪表报告的 \(size.0)×\(size.1) 尝试发送 \(h264 ? "H.264" : "JPEG")")
            }
            log("Yunmo 协商 \(size.0)×\(size.1)，\(h264 ? "H.264，无 ACK 门控" : (ackGated ? "JPEG，发送窗口2" : "JPEG，TCP 背压（不等 ACK）"))")
            return size
        } catch { close(); throw error }
    }
    private func receive(_ sock: TailingSocket) {
        do {
            while true {
                var firstRead = true
                let f = try YunmoProtocol.read(kove625X: kove625X, diagnostic: log) { count in
                    defer { firstRead = false }
                    return try sock.readExactly(count, timeout: 15, waitForFirstByte: (h264 || allowUnconfirmedMode) && firstRead)
                }
                if f.command != 0xa0 || f.payload.first != 0 {
                    let hex = f.command == 0x32 ? " hex=" + f.payload.map { String(format: "%02x", $0) }.joined() : ""
                    log(String(format: "Yunmo RX cmd=%02x payloadBytes=%d opcode=%02x%@", f.command, f.payload.count, f.payload.first ?? 0, hex))
                }
                condition.lock()
                switch f.command {
                case 0x32, 0x33:
                    if f.payload.count >= 8 {
                        let b = [UInt8](f.payload)
                        let w = Int(b[4]) << 8 | Int(b[5]), h = Int(b[6]) << 8 | Int(b[7])
                        if (16...1920).contains(w), (16...1080).contains(h) { rawSize = (w, h) }
                    }
                    if let next = YunmoProtocol.dimensions(f.payload) {
                        if let old = size, old != next { error = TailingError.protocolFailure("Yunmo 会话内尺寸改变，请重新启动") }
                        else { size = next }
                    } else if f.command == 0x33 && allowUnconfirmedMode && !kove625X && f.payload.isEmpty {
                        confirmed = true
                    }
                case 0xa0:
                    if f.payload.first == 6 || f.payload.first == 7 || f.payload.first == modeByte { confirmed = true }
                    else if f.payload.first == 5 || f.payload.first == 2 || f.payload.first == 3 { error = TailingError.protocolFailure("仪表已退出画面投屏") }
                    else if let id = YunmoProtocol.ack(f.payload), Int64(id) <= sent, Int64(id) > acked {
                        if acked < 0 { log("Yunmo 收到首个 JPEG ACK，帧号 \(id)") }
                        acked = Int64(id); lastAck = ProcessInfo.processInfo.systemUptime
                    }
                case 0x34: error = TailingError.protocolFailure("Yunmo 仪表拒绝显示请求")
                default: break
                }
                condition.broadcast(); let failed = error != nil; condition.unlock()
                if failed { return }
            }
        } catch {
            condition.lock(); if !closed { self.error = error }; condition.broadcast(); condition.unlock()
        }
    }
    func send(_ jpeg: Data) throws {
        let (socket, id) = try reserve()
        try socket.write(YunmoProtocol.jpeg(jpeg, id: id))
        if id == 0 { log("Yunmo 首帧 JPEG 已写入 TCP（\(jpeg.count) 字节）") }
    }
    func sendH264(_ frame: Data, width: Int = 0, height: Int = 0, rotation: UInt8 = 0) throws {
        let (sock, id): (TailingSocket, UInt32) = try {
            condition.lock(); defer { condition.unlock() }
            try checkLocked()
            guard let sock = self.socket, sent < Int64(UInt32.max) else { throw TailingError.closed }
            sent += 1
            return (sock, UInt32(sent))
        }()
        try sock.write(YunmoProtocol.h264(frame, id: id, width: UInt16(clamping: width), height: UInt16(clamping: height), rotation: rotation))
        if id == 0 { log("Yunmo 首帧 H.264 已写入 TCP（\(frame.count) 字节\(width > 0 ? "，\(width)×\(height)" : "")，前16字节=\(frame.prefix(16).map { String(format: "%02x", $0) }.joined())）") }
    }
    func checkHealth() throws { condition.lock(); defer { condition.unlock() }; try checkLocked() }
    func waitWritable() throws {
        condition.lock(); defer { condition.unlock() }
        guard ackGated else { try checkLocked(); return }
        let deadline = Date().addingTimeInterval(6)
        while !closed && error == nil && sent - acked >= 2 {
            if !condition.wait(until: deadline) { throw TailingError.timeout("Yunmo 等待图片确认") }
        }
        try checkLocked()
    }
    private func reserve() throws -> (TailingSocket, UInt32) {
        condition.lock(); defer { condition.unlock() }
        if !ackGated {
            try checkLocked()
            guard let socket, sent < Int64(UInt32.max) else { throw TailingError.closed }
            sent += 1
            return (socket, UInt32(sent))
        }
        let deadline = Date().addingTimeInterval(6)
        while !closed && error == nil && sent - acked >= 2 {
            if !condition.wait(until: deadline) { throw TailingError.timeout("Yunmo 等待图片确认") }
        }
        try checkLocked()
        if sent >= 0 && sent > acked && ProcessInfo.processInfo.systemUptime - lastAck > 6 {
            throw TailingError.timeout("Yunmo 图片确认超时")
        }
        guard let socket, sent < Int64(UInt32.max) else { throw TailingError.closed }
        if sent < 0 { lastAck = ProcessInfo.processInfo.systemUptime }
        sent += 1
        return (socket, UInt32(sent))
    }
    private func checkLocked() throws { if closed { throw TailingError.closed }; if let error { throw error } }
    func close() {
        condition.lock()
        guard !closed else { condition.unlock(); return }
        closed = true; let sock = socket; socket = nil; condition.broadcast(); condition.unlock()
        // Closing the socket promptly wakes pending I/O. Teardown is best effort and bounded.
        if let sock {
            if mirrorMode {
                try? sock.write(YunmoProtocol.simple(0xa0, Data([3])), timeout: 0.15)
            } else {
                try? sock.write(YunmoProtocol.simple(0xa0, Data([2])), timeout: 0.15)
            }
            try? sock.write(YunmoProtocol.simple(0xa0, Data([5])), timeout: 0.15)
            sock.close()
        }
    }
}
