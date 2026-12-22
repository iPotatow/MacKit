import Foundation
import IOKit

// AppleSMC's 80-byte request/reply. Only key info (9) and read (5) are used.
private struct SMCMessage {
    var key: UInt32
    var versionAndLimits: (UInt32, UInt32, UInt32, UInt32, UInt32, UInt32) = (0, 0, 0, 0, 0, 0)
    var size: UInt32 = 0, type: UInt32 = 0, attributes: UInt32 = 0
    var result: UInt8 = 0, status: UInt8 = 0, command: UInt8 = 0
    var index: UInt32 = 0
    var bytes: (UInt32, UInt32, UInt32, UInt32, UInt32, UInt32, UInt32, UInt32) = (0, 0, 0, 0, 0, 0, 0, 0)
}

extension Hardware {
    /// Live USB-C output. PowerOutDetails can lag by a minute, and the USB allocation is only a limit.
    static func outputWatts(_ controller: UUID) -> Double? {
        assert(MemoryLayout<SMCMessage>.offset(of: \.bytes) == 48)
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSMC"))
        guard service != 0 else { return nil }
        defer { IOObjectRelease(service) }
        var connection: io_connect_t = 0
        guard IOServiceOpen(service, mach_task_self_, 0, &connection) == KERN_SUCCESS else { return nil }
        defer { IOServiceClose(connection) }

        func fourCC(_ s: String) -> UInt32 { s.utf8.reduce(0) { $0 << 8 | UInt32($1) } }
        func read(_ key: String, _ type: String, _ size: UInt32) -> SMCMessage? {
            var request = SMCMessage(key: fourCC(key)), reply = SMCMessage(key: 0)
            func call(_ command: UInt8) -> Bool {
                request.command = command
                var count = MemoryLayout<SMCMessage>.size
                guard count == 80 else { return false }
                let status = IOConnectCallStructMethod(connection, 2, &request, 80, &reply, &count)
                return status == KERN_SUCCESS && count == 80 && reply.result == 0
            }
            guard call(9), reply.size == size, reply.type == fourCC(type) else { return nil }
            request.size = size; request.type = reply.type
            return call(5) ? reply : nil
        }

        // SMC channel numbers need not match USB-C port numbers. Join by the parent controller's UUID.
        for channel in 1...4 {
            let d = "D\(channel)"
            guard let id = read(d + "UI", "hex_", 16),
                  withUnsafeBytes(of: id.bytes, { UUID(uuid: $0.load(as: uuid_t.self)) }) == controller else { continue }
            guard let present = read(d + "PR", "ui8 ", 1), present.bytes.0 & 0xff != 0,
                  let v = read(d + "JV", "flt ", 4), let a = read(d + "JI", "flt ", 4) else { return nil }
            let volts = Float(bitPattern: v.bytes.0), amps = Float(bitPattern: a.bytes.0)
            // Allow some headroom around the USB PD range (5–48 V, up to 5 A).
            guard (4...51).contains(volts), amps > 0, amps <= 5.5 else { return nil }
            return Double(volts * amps)
        }
        return nil
    }
}
