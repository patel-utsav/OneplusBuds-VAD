import CoreBluetooth
import Foundation

// Observed on Nord Buds 4 Pro firmware 158.158.106.
func decodeMode(_ bytes: [UInt8]) -> String? {
    guard bytes.count == 14,
          bytes.prefix(6).elementsEqual([0xaa, 12, 0, 0, 4, 2]),
          bytes[7...11].elementsEqual([5, 0, 3, 1, 1]) else { return nil }
    switch (bytes[12], bytes[13]) {
    case (0, 1): return "Transparency"
    case (8, 0): return "Off"
    case (16, 0): return "ANC High"
    case (32, 0): return "ANC Moderate"
    case (64, 0): return "ANC Low"
    case (128, 0): return "ANC Auto"
    default: return nil
    }
}

enum Wear: String {
    case bothIn = "Both buds in"
    case leftOut = "Left bud out"
    case rightOut = "Right bud out"
    case unknown = "Wear state unknown"

    static func decode(_ bytes: [UInt8]) -> Wear? {
        guard bytes.count == 17,
              bytes.prefix(6).elementsEqual([0xaa, 15, 0, 0, 4, 2]),
              bytes[7...11].elementsEqual([8, 0, 2, 3, 1]),
              bytes[13] == 2, bytes[15] == 3 else { return nil }
        switch (bytes[12], bytes[14]) {
        case (7, 7): return .bothIn
        case (5, 7): return .leftOut
        case (7, 5): return .rightOut
        default: return .unknown
        }
    }
}

struct ModeObserver {
    private(set) var wear: Wear = .unknown
    private(set) var selected: String?

    mutating func report(_ bytes: [UInt8]) -> String? {
        if let state = Wear.decode(bytes) {
            wear = state
            return state.rawValue
        }
        guard let setting = decodeMode(bytes) else { return nil }
        if setting == "Off", wear == .leftOut || wear == .rightOut {
            return "Off while one bud is out"
        }
        selected = setting
        return setting
    }
}

// Successful replies have the same body as notifications after the status byte.
enum Query: UInt8 {
    case mode = 12, wear = 9

    var request: Data {
        switch self {
        case .mode: return Data([0xaa,9,0,0,12,1,201,2,0,1,1])
        case .wear: return Data([0xaa,7,0,0,9,1,202,0,0])
        }
    }

    func decode(_ bytes: [UInt8]) -> String? {
        guard bytes.count >= 10, bytes[4] == rawValue, bytes[5] == 0x81,
              bytes[6] == request[6], bytes[9] == 0 else { return nil }
        var event = bytes
        event[4] = 4
        event[5] = 2
        switch self {
        case .mode:
            event[9] = 3
            return decodeMode(event)
        case .wear:
            event[9] = 2
            return Wear.decode(event)?.rawValue
        }
    }
}

if CommandLine.arguments.contains("--test") {
    var reply: [UInt8] = [0xaa,12,0,0,12,129,201,5,0,0,1,1,128,0]
    precondition(Query.mode.decode(reply) == "ANC Auto")
    precondition(Query.mode.decode(Array(reply.dropLast())) == nil)
    reply[6] = 202
    precondition(Query.mode.decode(reply) == nil)
    reply[6] = 201
    reply[9] = 1
    precondition(Query.mode.decode(reply) == nil)
    let worn: [UInt8] = [0xaa,15,0,0,9,129,202,8,0,0,3,1,7,2,7,3,4]
    precondition(Query.wear.decode(worn) == Wear.bothIn.rawValue)
    var observer = ModeObserver()
    let auto: [UInt8] = [0xaa,12,0,0,4,2,44,5,0,3,1,1,128,0]
    let intensity: [UInt8] = [0xaa,12,0,0,4,2,45,5,0,3,4,1,64,0]
    precondition(observer.report(intensity) == nil)
    precondition(observer.report(auto) == "ANC Auto")
    for level: UInt8 in [64, 32, 16, 64] {
        let update = Array(intensity.prefix(12)) + [level, 0]
        precondition(observer.report(update) == nil)
        precondition(observer.selected == "ANC Auto")
    }
    precondition(observer.report(Array(auto.prefix(12)) + [64,0]) == "ANC Low")
    precondition(observer.report(intensity) == nil)
    precondition(observer.selected == "ANC Low")
    let left: [UInt8] = [0xaa,15,0,0,4,2,76,8,0,2,3,1,5,2,7,3,4]
    let right: [UInt8] = [0xaa,15,0,0,4,2,82,8,0,2,3,1,7,2,5,3,4]
    let both: [UInt8] = [0xaa,15,0,0,4,2,79,8,0,2,3,1,7,2,7,3,4]
    let off = Array(auto.prefix(12)) + [8, 0]
    precondition(observer.report(auto) == "ANC Auto")
    for (frame, side) in [(left, Wear.leftOut), (right, Wear.rightOut)] {
        precondition(observer.report(frame) == side.rawValue)
        precondition(observer.report(off) == "Off while one bud is out")
        precondition(observer.selected == "ANC Auto")
        precondition(observer.report(both) == Wear.bothIn.rawValue)
        precondition(observer.report(auto) == "ANC Auto")
    }
    precondition(observer.report(off) == "Off")
    precondition(observer.selected == "Off")
    precondition(Wear.decode(Array(left.dropLast())) == nil)
    for (hex, expected) in [
        ("aa0c000004020b05000301010001", "Transparency"),
        ("aa0c000004020c05000301018000", "ANC Auto"),
        ("aa0c000004020e05000301010800", "Off"),
        ("aa0c000004020f05000301018000", "ANC Auto"),
        ("aa0c000004022905000301011000", "ANC High"),
        ("aa0c000004022a05000301012000", "ANC Moderate"),
        ("aa0c000004022b05000301014000", "ANC Low"),
        ("aa0c000004022c05000301018000", "ANC Auto"),
        ("aa0c000004022d05000304014000", "ignored"),
        ("aa0c000004021005000304014000", "ignored")
    ] {
        var input = hex[...]
        var bytes = [UInt8]()
        while !input.isEmpty {
            bytes.append(UInt8(input.prefix(2), radix: 16)!)
            input = input.dropFirst(2)
        }
        precondition((decodeMode(bytes) ?? "ignored") == expected)
    }
    precondition(decodeMode([]) == nil)
    print("Mode and wear samples passed")
    exit(0)
}

let service = CBUUID(string: "0000079A-D102-11E1-9B23-00025B00A5A5")
let snapshot = CommandLine.arguments.contains("--snapshot")
let requests = CBUUID(string: "0100079A-D102-11E1-9B23-00025B00A5A5")
let events = CBUUID(string: "0200079A-D102-11E1-9B23-00025B00A5A5")

class Observer: NSObject, CBCentralManagerDelegate, CBPeripheralDelegate {
    var buds: CBPeripheral?
    var listening = false
    var modes = ModeObserver()
    var pending: Query = .mode

    func query(_ peripheral: CBPeripheral, _ channel: CBCharacteristic) {
        guard let output = channel.service?.characteristics?.first(where: { $0.uuid == requests }),
              output.properties.contains(.writeWithoutResponse),
              peripheral.canSendWriteWithoutResponse else {
            print("Status query channel unavailable")
            exit(1)
        }
        peripheral.writeValue(pending.request, for: output, type: .withoutResponse)
    }

    func centralManagerDidUpdateState(_ manager: CBCentralManager) {
        guard manager.state == .poweredOn else {
            print("Bluetooth state", manager.state.rawValue)
            return
        }
        let matches = manager.retrieveConnectedPeripherals(withServices: [service])
            .filter { $0.name?.contains("Nord Buds 4 Pro") == true }
        guard matches.count == 1 else {
            print("Expected one connected Nord Buds 4 Pro, found", matches.count)
            exit(1)
        }
        buds = matches[0]
        matches[0].delegate = self
        manager.connect(matches[0])
    }

    func centralManager(_ manager: CBCentralManager, didConnect peripheral: CBPeripheral) {
        peripheral.discoverServices([service])
    }

    func centralManager(_ manager: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral,
                        error: Error?) {
        print("Disconnected")
        exit(1)
    }

    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        guard let target = peripheral.services?.first(where: { $0.uuid == service }) else {
            print("Service unavailable")
            exit(1)
        }
        peripheral.discoverCharacteristics(snapshot ? [events, requests] : [events], for: target)
    }

    func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor target: CBService,
                    error: Error?) {
        guard let channel = target.characteristics?.first(where: { $0.uuid == events }),
              channel.properties.contains(.notify) else {
            print("Notification channel unavailable")
            exit(1)
        }
        peripheral.setNotifyValue(true, for: channel)
    }

    func peripheral(_ peripheral: CBPeripheral, didUpdateNotificationStateFor channel: CBCharacteristic,
                    error: Error?) {
        guard error == nil, channel.isNotifying else {
            print("Subscription failed")
            exit(1)
        }
        if snapshot {
            query(peripheral, channel)
            return
        }
        listening = true
        print("Listening for mode and wear changes for up to 150 seconds")
    }

    func peripheral(_ peripheral: CBPeripheral, didUpdateValueFor channel: CBCharacteristic,
                    error: Error?) {
        if snapshot {
            guard error == nil, channel.uuid == events, let data = channel.value,
                  let value = pending.decode(Array(data)) else { return }
            print(value)
            if pending == .wear { exit(0) }
            pending = .wear
            query(peripheral, channel)
            return
        }
        if error == nil, channel.uuid == events, let data = channel.value,
           let name = modes.report(Array(data)) {
            print(Date(), name)
        }
    }
}

setbuf(stdout, nil)
let observer = Observer()
let manager = CBCentralManager(delegate: observer, queue: nil)
RunLoop.main.run(until: Date(timeIntervalSinceNow: snapshot ? 10 : 150))
if !observer.listening {
    print(snapshot ? "Snapshot incomplete" : "Subscription timed out")
    exit(1)
}
