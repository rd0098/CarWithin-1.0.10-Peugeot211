import Foundation

private enum Failure: Error { case failed(String) }
private func expect(_ condition: @autoclosure () throws -> Bool, _ message: String) throws {
    if try !condition() { throw Failure.failed(message) }
}
private final class Box<T>: @unchecked Sendable {
    let lock = NSLock(); var value: T
    init(_ value: T) { self.value = value }
    func get() -> T { lock.lock(); defer { lock.unlock() }; return value }
    func set(_ value: T) { lock.lock(); self.value = value; lock.unlock() }
}
enum PxcConnection {
    enum Variant { case standard, ns150la, ns125la, ns150gx25, yilianTravel, qj600RS, ufr150vvl }
}
struct CfmotoProfile {
    let width: Int; let height: Int; let fps: Int; let bitrate: Int; let label: String
    var discoversEasyConn = false
    var pxcVariant: PxcConnection.Variant = .standard
    var acknowledgesInstrumentLog = false
    var requiresFreshVideoAfterCodecFailure = false
    var packageOverride: String? = nil
}
struct ConfigurationError: Error { let message: String; init(_ message: String) { self.message = message } }
final class ThinkerRideBLE {
    static let connected = DispatchSemaphore(value: 0)
    func connect(id: UUID, byteCat: Bool, ready: @escaping () -> Void, failure: @escaping (String) -> Void) { ready(); Self.connected.signal() }
    func stop() {}
}
@main struct MotorcycleProtocolTests {
    static func main() throws {
        let profilesByTransport: [(MotorcycleProfile.Transport, Set<MotorcycleProfile>)] = [
            (.easyConn, [.cfmoto700MT, .cfmoto800MT, .cfmoto675SRR, .benelliTRK, .vogeDS800X,
                         .zontes368E, .zontes368G, .zontes703RR, .qjSRT550, .ns150la, .sundiroNS125LA,
                         .ns150gx25, .wuyangNWG150, .zongshenRT150E, .ufr150vvl, .qjSaisai600RS, .cfmoto500SR, .vogeSR150C,
                         .kove800XEasyConn, .kove450RRHighPerf]),
            (.yunmo, [.kove625X, .moriniXCape1200, .peugeot211, .peugeot211JPEG]),
            (.thinkerRide, [.kove450Rally, .kove800X, .kove450R]),
            (.shouqu, [.shouqu, .shouqu5, .shouqu62, .shouqu5JPEG]),
            (.erya, [.koveInstrument, .kove650, .kove450RR]),
            (.kove24, [.kove800XTravel24]),
            (.kove450RRH264, [.kove450RRManIsland2]),
            (.kove800XEY, [.kove800XHard])
        ]
        try expect(Set(profilesByTransport.flatMap { $0.1 }) == Set(MotorcycleProfile.allCases), "every motorcycle profile has a tested transport")
        for (transport, expected) in profilesByTransport {
            try expect(Set(MotorcycleProfile.allCases.filter { $0.transport == transport }) == expected, "\(transport) profile mapping")
        }
        let p211 = MotorcycleProfile.peugeot211
        let p211Jpeg = MotorcycleProfile.peugeot211JPEG
        try expect(p211.transport == .yunmo && !p211.usesYunmoH264 && !p211.usesYunmoAckGate && !p211.usesYunmoRawSize && p211.usesYunmoPort && p211.defaultYunmoPort == 8200 && p211.defaultAddress == "192.168.4.1" && p211.fps == 10 && p211.height == 425 && p211.yunmoEncodeSize?.height == 425 && p211.yunmoModeByte == 7,
                   "Peugeot Pulsion 211 no-ACK JPEG profile")
        try expect(p211Jpeg.transport == .yunmo && p211Jpeg.usesYunmoH264 && p211Jpeg.yunmoEncodeSize?.width == 800 && p211Jpeg.yunmoEncodeSize?.height == 425 && p211Jpeg.usesYunmoPort && p211Jpeg.fps == 25 && p211Jpeg.height == 425 && p211Jpeg.yunmoModeByte == 6,
                   "Peugeot Pulsion 211 800x425 H.264 profile")
        let nwg = MotorcycleProfile.wuyangNWG150.pxcProfile
        try expect(nwg.width == 1024 && nwg.height == 600 && nwg.pxcVariant == .ns150la && nwg.discoversEasyConn,
                   "NWG150 uses its instrument canvas and the handshake tested on the vehicle")
        try expect(MotorcycleProfile.allCases.filter { $0.pxcProfile.acknowledgesInstrumentLog } == [.wuyangNWG150],
                   "NWG150-only acknowledgement is isolated from other presets")
        try expect(nwg.requiresFreshVideoAfterCodecFailure, "NWG150 resumes projection from a fresh frame")
        let honda = MotorcycleProfile.ns150la.pxcProfile
        try expect(honda.pxcVariant == .ns150la && honda.discoversEasyConn, "NS150LA uses its EasyConn variant")
        let ns150gx = MotorcycleProfile.ns150gx25.pxcProfile
        try expect(ns150gx.pxcVariant == .ns150gx25 && ns150gx.discoversEasyConn && ns150gx.width == 1600 && ns150gx.height == 700 && ns150gx.bitrate == 4_000_000,
                   "NS150GX 2025 uses its EasyConn variant and 2x 800x350 canvas")
        try expect(MotorcycleProfile.ns150gx25.menuTitle == MotorcycleProfile.ns150gx25.title, "verified NS150GX (2025) menu title omits experimental suffix")
        let rt150e = MotorcycleProfile.zongshenRT150E.pxcProfile
        try expect(rt150e.width == 480 && rt150e.height == 720 && rt150e.fps == 24 && rt150e.pxcVariant == .ns125la && rt150e.packageOverride == "net.easyconn.carman.easyride", "RT150E portrait PXC settings")
        try expect(MotorcycleProfile.allCases.filter { $0.pxcProfile.packageOverride != nil } == [.zongshenRT150E, .ufr150vvl], "PXC package override limited to the designated profiles")
        try expect(MotorcycleProfile.allCases.filter { $0.pxcProfile.pxcVariant != .standard } == [.ns150la, .sundiroNS125LA, .ns150gx25, .wuyangNWG150, .zongshenRT150E, .ufr150vvl, .qjSaisai600RS, .kove800XEasyConn],
                   "only known profiles use nonstandard PXC variants")
        try expect(MotorcycleProfile.kove625X.transport == .yunmo && MotorcycleProfile.kove450Rally.transport == .thinkerRide, "KOVE transports isolated")
        try expect(MotorcycleProfile.kove625X.menuTitle == MotorcycleProfile.kove625X.title, "verified 625X menu title")
        try expect(MotorcycleProfile.kove450RRManIsland2.menuTitle == MotorcycleProfile.kove450RRManIsland2.title, "road-tested 450RR H.264 omits experimental suffix")
        for profile in [MotorcycleProfile.shouqu, .shouqu5, .shouqu5JPEG, .shouqu62, .zontes368G] {
            try expect(profile.menuTitle.hasSuffix(CWL("（实验）")), "unverified or reproducibly unstable instrument remains experimental")
        }
        try expect(MotorcycleProfile.koveInstrument.menuTitle == MotorcycleProfile.koveInstrument.title + CWL("（实验）"), "Erya remains experimental")
        try expect(MotorcycleProfile.kove450Rally.byteCatBLE && !MotorcycleProfile.kove800X.byteCatBLE, "BLE dialect per model")
        try expect(MotorcycleProfile.benelliTRK.pxcProfile.discoversEasyConn, "new EasyConn discovery gated")
        let query = YunmoProtocol.simple(0xb0, Data([1, 0, 1]))
        try expect(query == Data([254,254,254,254,176,0,3,3,1,0,1,184]), "Yunmo query fixture")
        let data = Box(query)
        let frame = try YunmoProtocol.read { count in
            let pending = data.get(); guard pending.count >= count else { throw Failure.failed("truncated") }
            data.set(Data(pending.dropFirst(count))); return Data(pending.prefix(count))
        }
        try expect(frame.command == 0xb0 && frame.payload == Data([1,0,1]), "query decode")
        let shifted = Box(Data([0x12, 0x34, 0xfe, 0xfe]) + query)
        let shiftedFrame = try YunmoProtocol.read { n in
            let bytes = shifted.get(); guard bytes.count >= n else { throw Failure.failed("truncated resync") }
            shifted.set(Data(bytes.dropFirst(n))); return Data(bytes.prefix(n))
        }
        try expect(shiftedFrame.command == 0xb0 && shiftedFrame.payload == Data([1,0,1]), "noise and extra FE bytes resynchronized")
        var corrupt = query; corrupt[corrupt.count - 1] ^= 1
        let corruptBytes = Box(corrupt)
        var rejected = false
        do { _ = try YunmoProtocol.read { n in
            let bytes = corruptBytes.get(); corruptBytes.set(Data(bytes.dropFirst(n))); return Data(bytes.prefix(n))
        } } catch { rejected = true }
        try expect(rejected, "corrupt checksum rejected")
        for (command, length, trailer) in [(0xa0, 513, 0), (0x41, 512, 0), (0x41, 513, 1)] {
            var bytes = YunmoProtocol.simple(UInt8(command), Data(repeating: 0, count: length))
            bytes[bytes.count - 1] = UInt8(trailer)
            var accepted = true
            do { _ = try YunmoProtocol.read(kove625X: true) { count in
                let chunk = Data(bytes.prefix(count)); bytes.removeFirst(count); return chunk
            } } catch { accepted = false }
            try expect(!accepted, "625X exception requires the observed command, length and zero trailer")
        }
        let wire = try YunmoProtocol.jpeg(Data([255,216,255,217]), id: 0x12345678)
        try expect(wire.count == 72 && wire[4] == 0x1d && wire[15] == 0, "JPEG envelope")
        try expect(wire[5] == 0 && wire[6] == 2 && wire[8] == 4, "JPEG length")
        try expect(Array(wire[16..<20]) == [0x78,0x56,0x34,0x12], "JPEG frame ID")
        try expect(wire[12] == 175 && wire[13] == 3, "JPEG payload checksum")
        let h264Sample = Data([0, 0, 0, 1, 0x67, 0x42, 0x00, 0x1e, 0, 0, 0, 1, 0x65, 0x88])
        let h264Wire = try YunmoProtocol.h264(h264Sample, id: 0x01020304)
        try expect(h264Wire.count == 72 && h264Wire[4] == 0x1d && h264Wire[15] == 2, "H.264 envelope")
        try expect(h264Wire[5] == 0 && h264Wire[6] == 2 && h264Wire[8] == UInt8(h264Sample.count), "H.264 length and blocks")
        try expect(Array(h264Wire[16..<20]) == [0x04, 0x03, 0x02, 0x01], "H.264 frame ID")
        let h264Sum = h264Sample.reduce(UInt32(0)) { ($0 + UInt32($1)) & 0xffff }
        try expect(UInt16(h264Wire[12]) | (UInt16(h264Wire[13]) << 8) == UInt16(h264Sum), "H.264 payload checksum")
        try expect(YunmoProtocol.dimensions(Data([0,0,0,0,2,128,1,224]))!.0 == 640, "native dimensions")
        try expect(YunmoProtocol.dimensions(Data([0,0,0,0,255,255,255,255])) == nil, "dimension bounds")
        try expect(YunmoProtocol.ack(Data([0,0x78,0x56,0x34,0x12])) == 0x12345678, "ACK ID")
        let vh = ThinkerRideProtocol.videoHeader(width: 1280, height: 640)
        try expect(vh.count == 69 && Array(vh[65..<69]) == [5,0,2,128], "Thinker landscape video header")
        let ph = ThinkerRideProtocol.videoHeader(width: 600, height: 1024)
        try expect(Array(ph[65..<69]) == [2,88,4,0], "Thinker portrait video header")
        try expect(ThinkerRideProtocol.handshake.count == 290, "Thinker binary handshake")
        var seq: UInt16 = 0xffff
        let cats = ThinkerRideProtocol.byteCat(Data(repeating: 65, count: 120), sequence: &seq)
        try expect(cats.count == 2 && cats[0].count == 104 && cats[0][1] == 255 && cats[1][1] == 0 && seq == 1, "byteCat split and sequence wrap")
        var stream = ThinkerRideProtocol.JSONStream()
        try expect(stream.append(Data("{\"act\":\"send_pair".utf8)).isEmpty, "fragment retained")
        let objects = stream.append(Data("result\",\"result\":1}{\"a\":\"}\\\"\"}".utf8))
        try expect(objects.count == 2 && (objects[0]["result"] as? Int) == 1, "fragment assembly and escaped quote")
        try eryaFlow()
        try ityH264Flow()
        try easyConnQR()
        try socketFlow()
        try socketFlow(kove625X: true)
        try yunmoH264SocketFlow()
        try thinkerFlow()
        print("PASS motorcycle: Erya/Yunmo wire fixtures, bounds, JPEG/H.264, BLE framing, TCP negotiation, ACK backpressure, cancellation")
    }
    static func ityH264Flow() throws {
        let control = try TailingSocket.listening(localIP: "127.0.0.1", port: 0)
        let video = try TailingSocket.listening(localIP: "127.0.0.1", port: 0)
        let connection = EryaConnection(ityH264: true, log: { _ in })
        defer { connection.close(); control.close(); video.close() }
        let peerDone = DispatchSemaphore(value: 0)
        let peerError = Box<Error?>(nil)
        let sample = Data([0, 0, 0, 1, 0x65, 0x88])
        DispatchQueue.global().async {
            defer { peerDone.signal() }
            do {
                let c = try control.accept(remoteIP: "127.0.0.1")
                defer { c.close() }
                let activation = try EryaProtocol.readControl { try c.readExactly($0, timeout: 3) }
                try expect(activation["fun"] as? String == "activate", "ITY control startup")
                let v = try video.accept(remoteIP: "127.0.0.1")
                defer { v.close() }
                try expect(v.readExactly(16) == EryaProtocol.start(width: 1280, height: 640), "ITY start canvas")
                try v.write(Data([0xfe,0xfe,0x4f,0x4b,0x80,2,0,5,0,5,0x80,2,10,0xd0,7]))
                let frame = try v.readExactly(16 + sample.count, timeout: 3)
                try expect(frame[3] == 7 && frame.dropFirst(16) == sample, "ITY H.264 sends without JPEG ACK")
                try expect(v.readExactly(12) == EryaProtocol.packet(5), "ITY stop packet")
            } catch { peerError.set(error) }
        }
        let size = try connection.start(local: "127.0.0.1", target: "127.0.0.1",
                                        videoPort: video.localPort, controlPort: control.localPort)
        try expect(size == (1280, 640), "ITY negotiated canvas")
        try connection.sendH264(sample)
        connection.close()
        try expect(peerDone.wait(timeout: .now() + 4) == .success, "ITY shutdown")
        if let failure = peerError.get() { throw failure }
    }

    static func eryaFlow() throws {
        try expect(EryaProtocol.start() == Data([0xaa,0xbb,0xcc,4,0,0,0,0,4,0,0,0,0xe0,1,0x80,2]), "Erya independent start fixture")
        let wire = try EryaProtocol.jpeg(Data([255,216,255,217]), milliseconds: 0x12345678)
        try expect(wire == Data([0xaa,0xbb,0xcc,7,0,0,0,0,8,0,0,0,0x78,0x56,0x34,0x12,255,216,255,217]), "Erya JPEG fixture")
        let malformed = Box(Data([0xaa,0xbb,0xcc,15,0,0,0,0,255,255,255,255]))
        var rejected = false
        do { _ = try EryaProtocol.read { n in
            let b = malformed.get(); malformed.set(Data(b.dropFirst(n))); return Data(b.prefix(n))
        } } catch { rejected = true }
        try expect(rejected, "Erya oversized JSON rejected")
        let controlBytes = Box(Data([0x45,0x59,0,0,0,2,0,0,0,0,0x7b,0x7d]))
        let controlJSON = try EryaProtocol.readControl { n in
            let b = controlBytes.get(); controlBytes.set(Data(b.dropFirst(n))); return Data(b.prefix(n))
        }
        try expect(controlJSON.isEmpty, "Erya EY big endian JSON")
        for invalid in [Data([0xfe,0xfe]), Data([0x4f,0x4b,0,0,0,0,255,255,255,255,10,0xa4,1])] {
            let input = Box(invalid); var failed = false
            do { _ = try EryaProtocol.read { n in
                let b = input.get(); input.set(Data(b.dropFirst(n))); return Data(b.prefix(n))
            } } catch { failed = true }
            try expect(failed, "Erya rejects other protocol or invalid dimensions")
        }
        let control = try TailingSocket.listening(localIP: "127.0.0.1", port: 0)
        let video = try TailingSocket.listening(localIP: "127.0.0.1", port: 0)
        let retryVideoPort = try video.localPort
        video.close() // The peer opens video only after its control connection is accepted.
        let connection = EryaConnection(log: { _ in })
        defer { connection.close(); control.close(); video.close() }
        let mayAck = DispatchSemaphore(value: 0), done = DispatchSemaphore(value: 0)
        let peerError = Box<Error?>(nil)
        DispatchQueue.global().async {
            defer { done.signal() }
            do {
                let c = try control.accept(remoteIP: "127.0.0.1")
                Thread.sleep(forTimeInterval: 0.3)
                let delayedVideo = try TailingSocket.listening(localIP: "127.0.0.1", port: retryVideoPort)
                defer { delayedVideo.close() }
                let v = try delayedVideo.accept(remoteIP: "127.0.0.1")
                defer { c.close(); v.close() }
                try expect(v.readExactly(16) == EryaProtocol.start(), "Erya start on video TCP")
                // Split OK across writes to exercise exact TCP reads.
                try v.write(Data([0x4f])); try v.write(Data([0x4b,0xe0,1,0x80,2,0x80,2,0xe0,1,10,0xa4,1]))
                try expect(mayAck.wait(timeout: .now() + 3) == .success, "Erya ack gate")
                try v.write(Data([0xaa,0xbb,0xcc,15,0,0,0,0,9,0,0,0]) + Data("{\"ack\":1}".utf8))
                let jpeg = try v.readExactly(20)
                try expect(jpeg.prefix(12) == wire.prefix(12) && jpeg.suffix(4) == wire.suffix(4), "Erya frame on TCP")
                try expect(v.readExactly(12) == EryaProtocol.packet(5), "Erya stop packet")
            } catch { peerError.set(error) }
        }
        let size = try connection.start(local: "127.0.0.1", target: "127.0.0.1", videoPort: retryVideoPort, controlPort: control.localPort)
        try expect(size.0 == 640 && size.1 == 480, "Erya OK dimensions")
        let writable = DispatchSemaphore(value: 0), sendError = Box<Error?>(nil)
        DispatchQueue.global().async {
            defer { writable.signal() }
            do { try connection.waitWritable(); try connection.send(Data([255,216,255,217])) } catch { sendError.set(error) }
        }
        try expect(writable.wait(timeout: .now() + 0.1) == .timedOut, "Erya waits for first ACK")
        mayAck.signal()
        try expect(writable.wait(timeout: .now() + 3) == .success && sendError.get() == nil, "Erya ACK releases frame")
        let cancelled = DispatchSemaphore(value: 0)
        DispatchQueue.global().async { defer { cancelled.signal() }; do { try connection.waitWritable(); sendError.set(Failure.failed("extra permit")) } catch {} }
        try expect(cancelled.wait(timeout: .now() + 0.1) == .timedOut, "Erya consumes one permit")
        connection.close()
        try expect(cancelled.wait(timeout: .now() + 2) == .success, "Erya cancellation wakes producer")
        try expect(done.wait(timeout: .now() + 3) == .success && peerError.get() == nil && sendError.get() == nil, "Erya TCP teardown")
    }
    static func easyConnQR() throws {
        let ride = EasyConnInstrumentQR(text: "https://example.invalid/_ylqx?SSID=QJ%20Dash&PWD=demo+password&ip=192.168.0.1&action=0")
        try expect(ride?.ssid == "QJ Dash" && ride?.password == "demo+password" && ride?.address == "192.168.0.1"
                   && ride?.usesWiFiDirect == true, "EasyConn QR URL, literal plus and WLAN mode")
        let wifi = EasyConnInstrumentQR(text: #"WIFI:T:WPA;S:My\;Dash;P:example\:pass;;"#)
        try expect(wifi?.ssid == "My;Dash" && wifi?.password == "example:pass" && wifi?.usesWiFiDirect == false,
                   "EasyConn standard Wi-Fi QR with escaped separators")
        let open = EasyConnInstrumentQR(text: "WIFI:T:nopass;S:OpenDash;;")
        try expect(open?.password == "", "EasyConn explicit open network")
        let unknown = EasyConnInstrumentQR(text: "ssid=DIRECT-Dash&action=8")
        try expect(unknown?.password == nil && unknown?.usesWiFiDirect == true, "EasyConn missing password stays unknown")
        let moto = EasyConnInstrumentQR(text: "Wifi=Moto%20Dash#demo%23pass")
        try expect(moto?.ssid == "Moto Dash" && moto?.password == "demo#pass", "EasyConn MotoFun QR")
        try expect(EasyConnInstrumentQR(text: "ssid=Dash&port1=8200&port2=11113") == nil, "EasyConn does not import EYLink port pairs")
        try expect(EasyConnInstrumentQR(text: "ssid=Dash&ip=8.8.8.8") == nil, "EasyConn rejects nonlocal target address")
        try expect(EasyConnInstrumentQR(text: "https://example.invalid/download?name=App") == nil, "EasyConn rejects unrelated URL")
    }
    static func thinkerFlow() throws {
        let connection = ThinkerRideConnection(profile: .kove450Rally, log: { _ in })
        let failureBox = Box<Error?>(nil), started = DispatchSemaphore(value: 0)
        DispatchQueue.global().async {
            defer { started.signal() }
            do { _ = try connection.start(local: "127.0.0.1", target: "127.0.0.1", device: UUID()) }
            catch { failureBox.set(error) }
        }
        try expect(ThinkerRideBLE.connected.wait(timeout: .now() + 3) == .success, "listeners ready before BLE")
        let control = try TailingSocket.create(), heartbeat = try TailingSocket.create(), video = try TailingSocket.create()
        defer { connection.close(); control.close(); heartbeat.close(); video.close() }
        try control.connect(localIP: "127.0.0.1", remoteIP: "127.0.0.1", port: 17818)
        let opening = try control.readExactly(6)
        try expect(Array(opening.prefix(2)) == [0xee,0xfd], "Thinker TUC query")
        let length = opening.dropFirst(2).reduce(0) { ($0 << 8) | Int($1) }
        _ = try control.readExactly(length + 1)
        try control.write(ThinkerRideProtocol.keepalive)
        try expect(try control.readExactly(6) == ThinkerRideProtocol.keepalive, "control heartbeat echo")
        try expect(try control.readExactly(290) == ThinkerRideProtocol.handshake, "binary handshake after first packet")
        try heartbeat.connect(localIP: "127.0.0.1", remoteIP: "127.0.0.1", port: 15457)
        try expect(try heartbeat.readExactly(6, timeout: 2) == ThinkerRideProtocol.keepalive, "dedicated heartbeat")
        try video.connect(localIP: "127.0.0.1", remoteIP: "127.0.0.1", port: 15456)
        try expect(try video.readExactly(69) == ThinkerRideProtocol.videoHeader(width: 1280, height: 640), "TCP landscape header")
        try expect(started.wait(timeout: .now() + 2) == .success, "Thinker video ready")
        if let failure = failureBox.get() { throw failure }
        let sample = Data([0,0,0,1,0x65,0x88])
        try connection.send(sample)
        try expect(try video.readExactly(sample.count) == sample, "Annex-B transport")
        connection.close()
        var rejected = false
        do { try connection.send(sample) } catch { rejected = true }
        try expect(rejected, "Thinker stopped connection rejects frames")
    }
    static func socketFlow(kove625X: Bool = false) throws {
        let server = try TailingSocket.listening(localIP: "127.0.0.1", port: 8200)
        let peerError = Box<Error?>(nil), frames = Box(0)
        let mayAck = DispatchSemaphore(value: 0), peerDone = DispatchSemaphore(value: 0)
        DispatchQueue.global().async {
            defer { peerDone.signal() }
            do {
                let socket = try server.accept(remoteIP: "127.0.0.1"); defer { socket.close() }
                let query = try YunmoProtocol.read { try socket.readExactly($0) }
                try expect(query.command == 0xb0, "TCP dimension query")
                let mode = try YunmoProtocol.read { try socket.readExactly($0) }
                try expect(mode.command == 0xa0 && mode.payload == Data([6]), "TCP mode request")
                if kove625X {
                    var payload = Data(repeating: 0, count: 513)
                    payload[512] = 0x47 // Reproduces the observed calculated checksum of 0x8e.
                    var auxiliary = YunmoProtocol.simple(0x41, payload)
                    try expect(auxiliary.last == 0x8e, "625X auxiliary checksum fixture")
                    auxiliary[auxiliary.count - 1] = 0
                    try socket.write(auxiliary)
                }
                try socket.write(YunmoProtocol.simple(0x32, Data([0,0,0,0,2,128,1,224])))
                if kove625X {
                    try socket.write(YunmoProtocol.simple(0x33, Data()))
                    for _ in 0..<2 {
                        let retry = try YunmoProtocol.read { try socket.readExactly($0, timeout: 4) }
                        try expect(retry.command == 0xa0 && retry.payload == Data([6]), "625X retries mode before falling back")
                    }
                } else {
                    try socket.write(YunmoProtocol.simple(0xa0, Data([6])))
                }
                for i in 0..<3 {
                    let h = [UInt8](try socket.readExactly(40))
                    let length = (0..<4).reduce(0) { $0 | Int(h[8+$1]) << (8*$1) }
                    _ = try socket.readExactly((length + 31) / 32 * 32)
                    try expect(h[16] == i && h[15] == 0, "TCP media frame ID/type")
                    frames.set(i + 1)
                    if i == 1 { _ = mayAck.wait(timeout: .now() + 4); try socket.write(YunmoProtocol.simple(0xa0, Data([0,1,0,0,0]))) }
                }
                _ = try socket.readExactly(1, timeout: 4)
            } catch { peerError.set(error) }
        }
        let connection = YunmoConnection(kove625X: kove625X, log: { _ in }); defer { connection.close(); server.close() }
        let size = try connection.start(local: "127.0.0.1", target: "127.0.0.1")
        try expect(size.0 == 640 && size.1 == 480, "TCP negotiated size")
        try connection.send(Data([255,216,255,217])); try connection.send(Data([255,216,255,217]))
        let third = DispatchSemaphore(value: 0)
        DispatchQueue.global().async { do { try connection.send(Data([255,216,255,217])) } catch { peerError.set(error) }; third.signal() }
        try expect(third.wait(timeout: .now() + 0.2) == .timedOut, "window blocks third frame")
        mayAck.signal()
        try expect(third.wait(timeout: .now() + 3) == .success, "ACK releases window")
        try connection.send(Data([255,216,255,217]))
        let cancelled = DispatchSemaphore(value: 0)
        DispatchQueue.global().async { do { try connection.send(Data([1])) ; peerError.set(Failure.failed("send after close")) } catch { }; cancelled.signal() }
        Thread.sleep(forTimeInterval: 0.1); connection.close()
        try expect(cancelled.wait(timeout: .now() + 2) == .success, "close wakes blocked producer")
        _ = peerDone.wait(timeout: .now() + 2)
        // Server may stop reading after teardown; client cancellation must remain prompt.
        try expect(frames.get() == 3, "three frames received")
        if let error = peerError.get() { throw error }
    }

    static func yunmoH264SocketFlow() throws {
        let port: UInt16 = 10240
        let server = try TailingSocket.listening(localIP: "127.0.0.1", port: port)
        let peerError = Box<Error?>(nil), frames = Box(0)
        let peerDone = DispatchSemaphore(value: 0)
        DispatchQueue.global().async {
            defer { peerDone.signal() }
            do {
                let socket = try server.accept(remoteIP: "127.0.0.1"); defer { socket.close() }
                let query = try YunmoProtocol.read { try socket.readExactly($0) }
                try expect(query.command == 0xb0, "Yunmo H.264 TCP dimension query")
                let mode = try YunmoProtocol.read { try socket.readExactly($0) }
                try expect(mode.command == 0xa0 && mode.payload == Data([6]), "Yunmo H.264 TCP mode request")
                try socket.write(YunmoProtocol.simple(0x32, Data([0, 0, 0, 0, 3, 32, 1, 224])))
                try socket.write(YunmoProtocol.simple(0xa0, Data([6])))
                for i in 0..<3 {
                    let h = [UInt8](try socket.readExactly(40))
                    let length = (0..<4).reduce(0) { $0 | Int(h[8 + $1]) << (8 * $1) }
                    _ = try socket.readExactly((length + 31) / 32 * 32)
                    try expect(h[4] == 0x1d && h[15] == 2 && h[16] == i, "Yunmo H.264 frame ID/type")
                    frames.set(i + 1)
                }
            } catch { peerError.set(error) }
        }
        let connection = YunmoConnection(allowUnconfirmedMode: true, h264: true, log: { _ in })
        defer { connection.close(); server.close() }
        let size = try connection.start(local: "127.0.0.1", target: "127.0.0.1", port: port)
        try expect(size.0 == 800 && size.1 == 480, "Yunmo H.264 negotiated size")
        let sample = Data([0, 0, 0, 1, 0x65, 0x88])
        for _ in 0..<3 { try connection.sendH264(sample) }
        _ = peerDone.wait(timeout: .now() + 2)
        try expect(frames.get() == 3, "three Yunmo H.264 frames received without ACK")
        if let error = peerError.get() { throw error }
    }
}
