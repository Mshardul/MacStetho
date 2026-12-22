import Darwin
import Foundation
import MacStethoCore

/// Reads whole-Mac interface counters. Checked by hand, never by tests.
///
/// The author never runs this while building. Loopback is left out. Only interfaces that are up are counted.
/// Counters come from `if_data64` through sysctl `NET_RT_IFLIST2`, so they are 64-bit.
public struct SystemInterfaceTrafficReader: InterfaceTrafficReading {
    /// A reader of this Mac's interface counters.
    public init() {}

    /// Bytes received and sent now, summed across interfaces that are up. Throws `ReadError`.
    public func counters() async throws -> InterfaceCounters {
        let buffer = try Self.interfaceList()
        return try Self.sum(buffer)
    }

    /// The routing interface list with 64-bit statistics.
    private static func interfaceList() throws -> Data {
        var mib: [Int32] = [CTL_NET, PF_ROUTE, 0, 0, NET_RT_IFLIST2, 0]
        var length = 0
        guard sysctl(&mib, u_int(mib.count), nil, &length, nil, 0) == 0, length > 0 else {
            throw ReadError.fromErrno()
        }
        var bytes = [UInt8](repeating: 0, count: length)
        let filled = bytes.withUnsafeMutableBytes { raw in
            sysctl(&mib, u_int(mib.count), raw.baseAddress, &length, nil, 0)
        }
        guard filled == 0 else { throw ReadError.fromErrno() }
        return Data(bytes.prefix(length))
    }

    /// Walks `RTM_IFINFO2` messages and adds up non-loopback interfaces that are up.
    private static func sum(_ buffer: Data) throws -> InterfaceCounters {
        var received: UInt64 = 0
        var sent: UInt64 = 0
        var offset = 0
        while offset + MemoryLayout<UInt16>.size <= buffer.count {
            let messageLength = Int(buffer.loadUnaligned(fromByteOffset: offset, as: UInt16.self))
            guard messageLength > 0, offset + messageLength <= buffer.count else { throw ReadError.unavailable }
            add(header(in: buffer, at: offset, length: messageLength), received: &received, sent: &sent)
            offset += messageLength
        }
        return InterfaceCounters(receivedBytes: received, sentBytes: sent)
    }

    /// The `if_msghdr2` at this offset, or nil when the message is another routing type.
    private static func header(in buffer: Data, at offset: Int, length: Int) -> if_msghdr2? {
        guard length >= MemoryLayout<if_msghdr2>.size else { return nil }
        var header = if_msghdr2()
        _ = withUnsafeMutableBytes(of: &header) { dest in
            buffer.copyBytes(to: dest, from: offset..<(offset + MemoryLayout<if_msghdr2>.size))
        }
        return header.ifm_type == UInt8(RTM_IFINFO2) ? header : nil
    }

    /// Adds one interface that is up and is not loopback.
    private static func add(_ header: if_msghdr2?, received: inout UInt64, sent: inout UInt64) {
        guard let header else { return }
        let flags = header.ifm_flags
        guard flags & IFF_UP != 0, flags & IFF_LOOPBACK == 0 else { return }
        received += header.ifm_data.ifi_ibytes
        sent += header.ifm_data.ifi_obytes
    }
}

extension Data {
    /// Loads a value from this data without requiring alignment.
    fileprivate func loadUnaligned<T>(fromByteOffset offset: Int, as type: T.Type) -> T {
        withUnsafeBytes { $0.loadUnaligned(fromByteOffset: offset, as: type) }
    }
}
