import Foundation

/// Whole-Mac bytes received and sent, summed across interfaces that are up. Loopback is left out.
public struct InterfaceCounters: Equatable, Sendable {
    /// Bytes received.
    public let receivedBytes: UInt64
    /// Bytes sent.
    public let sentBytes: UInt64

    /// Counters at one moment.
    public init(receivedBytes: UInt64, sentBytes: UInt64) {
        self.receivedBytes = receivedBytes
        self.sentBytes = sentBytes
    }
}

/// Reads whole-Mac interface counters.
public protocol InterfaceTrafficReading: Sendable {
    /// Bytes received and sent now. Throws `ReadError`.
    func counters() async throws -> InterfaceCounters
}

/// One process's bytes since that process started, from one `nettop` sample. Names from `nettop` are not used.
public struct AppTrafficSample: Equatable, Sendable {
    /// The process number, used only to resolve the name, start time and owner.
    public let pid: Int32
    /// Bytes received since the process started.
    public let receivedBytes: UInt64
    /// Bytes sent since the process started.
    public let sentBytes: UInt64

    /// One process in one sample.
    public init(pid: Int32, receivedBytes: UInt64, sentBytes: UInt64) {
        self.pid = pid
        self.receivedBytes = receivedBytes
        self.sentBytes = sentBytes
    }
}

/// Reads per-process traffic. The real reader runs `nettop` with lookups off.
public protocol AppTrafficReading: Sendable {
    /// One sample of every process `nettop` lists. Throws `ReadError`.
    func sample() async throws -> [AppTrafficSample]
}

/// One process's traffic after its pid has been resolved to a name, start time and owner.
public struct ResolvedAppTraffic: Equatable, Sendable {
    /// The executable's name only, never a path.
    public let name: String
    /// When the process started. With the name, this is the ledger identity.
    public let startedAt: Date
    /// The app it belongs to.
    public let owner: OwnerApp
    /// Whether it is part of macOS.
    public let isSystem: Bool
    /// Bytes received since the process started.
    public let receivedBytes: UInt64
    /// Bytes sent since the process started.
    public let sentBytes: UInt64

    /// One resolved process in one sample.
    public init(
        name: String, startedAt: Date, owner: OwnerApp, isSystem: Bool, receivedBytes: UInt64, sentBytes: UInt64
    ) {
        self.name = name
        self.startedAt = startedAt
        self.owner = owner
        self.isSystem = isSystem
        self.receivedBytes = receivedBytes
        self.sentBytes = sentBytes
    }
}

/// Whether a connection is TCP or UDP.
public enum ConnectionTransport: Equatable, Sendable {
    case tcp
    case udp
}

/// One current connection. The remote address is numeric; no host name is looked up.
public struct NetworkConnection: Equatable, Sendable {
    /// The remote address as numbers.
    public let remoteAddress: String
    /// The remote port.
    public let remotePort: UInt16
    /// The local port.
    public let localPort: UInt16
    /// TCP or UDP.
    public let transport: ConnectionTransport

    /// One connection.
    public init(remoteAddress: String, remotePort: UInt16, localPort: UInt16, transport: ConnectionTransport) {
        self.remoteAddress = remoteAddress
        self.remotePort = remotePort
        self.localPort = localPort
        self.transport = transport
    }
}

/// Connections for one process. A refused read is `notShown`, never an empty list pretending there are none.
public enum ProcessConnections: Equatable, Sendable {
    /// The sockets that have a remote address. Empty means none right now.
    case sockets([NetworkConnection])
    /// The process could not be read.
    case notShown
}

/// Current connections for the processes that were asked for.
public struct ConnectionList: Equatable, Sendable {
    /// Sockets or `notShown`, keyed by process id.
    public let byProcess: [Int32: ProcessConnections]

    /// A list of connections.
    public init(byProcess: [Int32: ProcessConnections]) {
        self.byProcess = byProcess
    }
}

/// Reads current connections. Listening sockets are left out; those stay on the Processes Ports view.
public protocol ConnectionReading: Sendable {
    /// Connections for these processes. Throws `ReadError` when the list as a whole could not be read.
    /// A process whose files are refused is `notShown` for that pid.
    func connections(for processIDs: [Int32]) async throws -> ConnectionList
}

/// Clears today's ledger file. Clear history is the caller.
public protocol DayLedgerClearing: Sendable {
    /// Deletes the saved ledger. A missing file is already clear.
    func clear() throws
}

/// An interface reader that cannot read.
public struct NoInterfaceTraffic: InterfaceTrafficReading {
    /// A reader that always fails.
    public init() {}
    /// Always throws `ReadError.unavailable`.
    public func counters() async throws -> InterfaceCounters { throw ReadError.unavailable }
}

/// An app-traffic reader that cannot read.
public struct NoAppTrafficReading: AppTrafficReading {
    /// A reader that always fails.
    public init() {}
    /// Always throws `ReadError.unavailable`.
    public func sample() async throws -> [AppTrafficSample] { throw ReadError.unavailable }
}

/// A connection reader that cannot read.
public struct NoConnections: ConnectionReading {
    /// A reader that always fails.
    public init() {}
    /// Always throws `ReadError.unavailable`.
    public func connections(for processIDs: [Int32]) async throws -> ConnectionList {
        throw ReadError.unavailable
    }
}

/// Today's bytes for one owning app, or for one unowned process.
public struct DayLedgerRow: Equatable, Sendable {
    /// The owning app, or the process name when there is no owner.
    public let name: String
    /// Bytes received today that were recorded.
    public let receivedBytes: UInt64
    /// Bytes sent today that were recorded.
    public let sentBytes: UInt64
    /// Bytes while the owning app was open. Nil for an unowned process, which has no split.
    public let bytesWhileOpen: UInt64?
    /// Bytes while the owning app was closed. Nil for an unowned process, which has no split.
    public let bytesWhileClosed: UInt64?
    /// Whether the owning app is open, from the latest sample. Nil when there is no owning app.
    public let ownerIsRunning: Bool?
    /// Whether every process grouped on this row is part of macOS.
    public let isSystem: Bool
    /// The executable names grouped on this row.
    public let processNames: [String]

    /// One row of today's traffic.
    public init(
        name: String, receivedBytes: UInt64, sentBytes: UInt64, bytesWhileOpen: UInt64?, bytesWhileClosed: UInt64?,
        ownerIsRunning: Bool?, isSystem: Bool, processNames: [String]
    ) {
        self.name = name
        self.receivedBytes = receivedBytes
        self.sentBytes = sentBytes
        self.bytesWhileOpen = bytesWhileOpen
        self.bytesWhileClosed = bytesWhileClosed
        self.ownerIsRunning = ownerIsRunning
        self.isSystem = isSystem
        self.processNames = processNames
    }
}

/// Whole-Mac bytes today, from interface counters. Nil on the ledger means no interface sample yet, never zero.
public struct WholeMacToday: Equatable, Sendable {
    /// Bytes received since the midnight baseline.
    public let receivedBytes: UInt64
    /// Bytes sent since the midnight baseline.
    public let sentBytes: UInt64

    /// Today's whole-Mac totals.
    public init(receivedBytes: UInt64, sentBytes: UInt64) {
        self.receivedBytes = receivedBytes
        self.sentBytes = sentBytes
    }
}
