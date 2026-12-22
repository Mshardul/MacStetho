import Darwin
import Foundation
import MacStethoCore

/// Thin wrappers over libproc. Each per-process read gives nil when the process is gone or refuses.
///
/// Reads only numbers, names, paths and socket ports. Never arguments, environment or file contents.
enum LibProc {
    /// Seconds in one tick of the processor time that `proc_pid_rusage` reports.
    private static let secondsPerTick: Double = {
        var base = mach_timebase_info_data_t()
        guard mach_timebase_info(&base) == KERN_SUCCESS, base.denom > 0 else { return 1e-9 }
        return Double(base.numer) / Double(base.denom) / 1e9
    }()

    /// Every process number on the Mac.
    static func allProcessNumbers() throws(ReadError) -> [Int32] {
        let estimate = proc_listallpids(nil, 0)
        guard estimate > 0 else { throw ReadError.fromErrno() }
        // Room for processes that start between the two calls.
        var numbers = [Int32](repeating: 0, count: Int(estimate) * 2)
        let found = numbers.withUnsafeMutableBytes { proc_listallpids($0.baseAddress, Int32($0.count)) }
        guard found > 0 else { throw ReadError.fromErrno() }
        return numbers.prefix(Int(found)).filter { $0 >= 0 }
    }

    /// The process's owner, start time and short name.
    static func bsdInfo(_ id: Int32) -> proc_bsdinfo? {
        var info = proc_bsdinfo()
        let size = Int32(MemoryLayout<proc_bsdinfo>.size)
        guard proc_pidinfo(id, PROC_PIDTBSDINFO, 0, &info, size) == size else { return nil }
        return info
    }

    /// Processor seconds used since start and the memory footprint, as Activity Monitor counts memory.
    static func usage(_ id: Int32) -> (cpuSeconds: Double, footprintBytes: Int64)? {
        var info = rusage_info_v4()
        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) { proc_pid_rusage(id, RUSAGE_INFO_V4, $0) }
        }
        guard result == 0 else { return nil }
        let ticks = Double(info.ri_user_time) + Double(info.ri_system_time)
        return (ticks * secondsPerTick, Int64(clamping: info.ri_phys_footprint))
    }

    /// The executable's path. Callers keep only what it says, never the path.
    static func executablePath(_ id: Int32) -> String? {
        var buffer = [UInt8](repeating: 0, count: Int(MAXPATHLEN) * 4)
        let length = buffer.withUnsafeMutableBytes { proc_pidpath(id, $0.baseAddress, UInt32($0.count)) }
        guard length > 0 else { return nil }
        return String(bytes: buffer.prefix(Int(length)), encoding: .utf8)
    }

    /// The process's parent number.
    static func parentID(_ id: Int32) -> Int32? {
        bsdInfo(id).map { Int32(bitPattern: $0.pbi_ppid) }
    }

    /// The TCP ports the process listens on, smallest first. Empty when they cannot be read.
    static func listeningPorts(_ id: Int32) -> [Int] {
        readableListeningPorts(id) ?? []
    }

    /// The same, but nil when the process's files cannot be read, so "none" and "not shown" differ.
    static func readableListeningPorts(_ id: Int32) -> [Int]? {
        guard let sockets = socketFiles(id) else { return nil }
        return Set(sockets.compactMap { listeningPort(id, file: $0) }).sorted()
    }

    /// Sockets that have a remote address. Listening TCP is left out. Nil when the files cannot be read.
    static func readableConnections(_ id: Int32) -> [NetworkConnection]? {
        guard let sockets = socketFiles(id) else { return nil }
        return sockets.compactMap { connection(id, file: $0) }
    }

    /// Socket file numbers, or nil when the process's files cannot be read.
    private static func socketFiles(_ id: Int32) -> [Int32]? {
        let needed = proc_pidinfo(id, PROC_PIDLISTFDS, 0, nil, 0)
        guard needed > 0 else { return needed == 0 ? [] : nil }
        let stride = MemoryLayout<proc_fdinfo>.stride
        var files = [proc_fdinfo](repeating: proc_fdinfo(), count: Int(needed) / stride + 8)
        let filled = files.withUnsafeMutableBytes {
            proc_pidinfo(id, PROC_PIDLISTFDS, 0, $0.baseAddress, Int32($0.count))
        }
        guard filled > 0 else { return nil }
        return files.prefix(Int(filled) / stride)
            .filter { $0.proc_fdtype == UInt32(PROX_FDTYPE_SOCKET) }
            .map(\.proc_fd)
    }

    /// The local port of a TCP socket that is listening, or nil for any other file.
    private static func listeningPort(_ id: Int32, file: Int32) -> Int? {
        guard let info = socketInfo(id, file: file), info.psi.soi_kind == SOCKINFO_TCP,
            info.psi.soi_proto.pri_tcp.tcpsi_state == TSI_S_LISTEN
        else { return nil }
        return Int(port(info.psi.soi_proto.pri_tcp.tcpsi_ini.insi_lport))
    }

    /// A TCP or UDP socket with a non-zero foreign address. Listening TCP is left out.
    private static func connection(_ id: Int32, file: Int32) -> NetworkConnection? {
        guard let info = socketInfo(id, file: file) else { return nil }
        if info.psi.soi_kind == SOCKINFO_TCP {
            guard info.psi.soi_proto.pri_tcp.tcpsi_state != TSI_S_LISTEN else { return nil }
            return connection(info.psi.soi_proto.pri_tcp.tcpsi_ini, transport: .tcp)
        }
        if info.psi.soi_kind == SOCKINFO_IN {
            return connection(info.psi.soi_proto.pri_in, transport: .udp)
        }
        return nil
    }

    private static func socketInfo(_ id: Int32, file: Int32) -> socket_fdinfo? {
        var info = socket_fdinfo()
        let size = Int32(MemoryLayout<socket_fdinfo>.size)
        guard proc_pidfdinfo(id, file, PROC_PIDFDSOCKETINFO, &info, size) == size else { return nil }
        return info
    }

    /// A connection from internet socket info, or nil when there is no remote address.
    private static func connection(_ ini: in_sockinfo, transport: ConnectionTransport) -> NetworkConnection? {
        guard let address = numericAddress(ini) else { return nil }
        return NetworkConnection(
            remoteAddress: address, remotePort: port(ini.insi_fport), localPort: port(ini.insi_lport),
            transport: transport)
    }

    /// The foreign address as numbers. Nil when it is missing or zero. Never a host name.
    private static func numericAddress(_ ini: in_sockinfo) -> String? {
        if ini.insi_vflag & UInt8(INI_IPV6) != 0 {
            var addr = ini.insi_faddr.ina_6
            guard !isZero(addr) else { return nil }
            return withUnsafePointer(to: &addr) { formatted(AF_INET6, $0, size: INET6_ADDRSTRLEN) }
        }
        if ini.insi_vflag & UInt8(INI_IPV4) != 0 {
            var addr = ini.insi_faddr.ina_46.i46a_addr4
            guard addr.s_addr != 0 else { return nil }
            return withUnsafePointer(to: &addr) { formatted(AF_INET, $0, size: INET_ADDRSTRLEN) }
        }
        return nil
    }

    private static func formatted(_ family: Int32, _ addr: UnsafeRawPointer, size: Int32) -> String? {
        var buffer = [CChar](repeating: 0, count: Int(size))
        guard inet_ntop(family, addr, &buffer, socklen_t(size)) != nil else { return nil }
        let utf8 = buffer.prefix { $0 != 0 }.map { UInt8(bitPattern: $0) }
        return String(bytes: utf8, encoding: .utf8)
    }

    private static func isZero(_ addr: in6_addr) -> Bool {
        withUnsafeBytes(of: addr) { $0.allSatisfy { $0 == 0 } }
    }

    /// Ports in `in_sockinfo` are in network byte order.
    private static func port(_ value: Int32) -> UInt16 {
        UInt16(bigEndian: UInt16(truncatingIfNeeded: value))
    }
}

extension ReadError {
    /// The fixed reason for the last failed system call: refused, or anything else.
    static func fromErrno() -> ReadError {
        errno == EPERM || errno == EACCES ? .permissionDenied : .unavailable
    }
}
