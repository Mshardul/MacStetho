import Foundation
import MacStethoCore

/// Reads current connections with libproc. Checked by hand, never by tests.
///
/// Listening sockets are left out. A refused read is `notShown`, never an empty list. Addresses are
/// numbers only; no host name is looked up.
public struct SystemConnectionReader: ConnectionReading {
    /// A reader of this Mac's connections.
    public init() {}

    /// Connections for these processes. A process whose files are refused is `notShown` for that pid.
    public func connections(for processIDs: [Int32]) async throws -> ConnectionList {
        var byProcess: [Int32: ProcessConnections] = [:]
        for id in processIDs {
            try Task.checkCancellation()
            if let sockets = LibProc.readableConnections(id) {
                byProcess[id] = .sockets(sockets)
            } else {
                byProcess[id] = .notShown
            }
        }
        return ConnectionList(byProcess: byProcess)
    }
}
