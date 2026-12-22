import Foundation
import MacStethoCore
import MacStethoSettings

extension NetworkKeeper {
    func readRates(limits: NetworkLimits) async -> LiveRate {
        do {
            var samples: [(InterfaceCounters, Date)] = []
            for index in 0..<limits.rateSamples {
                if index > 0 { try await pause(.milliseconds(limits.rateSpacingMilliseconds)) }
                let counters = try await interfaces.counters()
                let taken = now()
                ledger.update { $0.addInterfaceSample(counters, at: taken) }
                samples.append((counters, taken))
            }
            guard let first = samples.first, let last = samples.last else {
                return LiveRate(receive: nil, send: nil, failed: true, permission: false)
            }
            let seconds = last.1.timeIntervalSince(first.1)
            // A counter that fell was reset: no rate can be told from it, and none is made up.
            guard seconds > 0, last.0.receivedBytes >= first.0.receivedBytes, last.0.sentBytes >= first.0.sentBytes
            else {
                return LiveRate(receive: nil, send: nil, failed: true, permission: false)
            }
            return LiveRate(
                receive: rise(first.0.receivedBytes, last.0.receivedBytes) / seconds,
                send: rise(first.0.sentBytes, last.0.sentBytes) / seconds, failed: false, permission: false)
        } catch {
            let permission = (error as? ReadError) == .permissionDenied
            return LiveRate(receive: nil, send: nil, failed: true, permission: permission)
        }
    }

    func readInventory() async -> [InventoryProcess] {
        (try? await inventory.inventory(limit: 10_000, gap: .zero))?.processes ?? []
    }

    func readApps(limits: NetworkLimits, listing: [InventoryProcess]) async -> AppRates {
        do {
            let first = try await resolvedSample(listing: listing)
            let firstTaken = now()
            try await pause(.milliseconds(limits.rateSpacingMilliseconds))
            let second = try await resolvedSample(listing: listing)
            let secondTaken = now()
            ledger.update {
                $0.addAppSample(first, at: firstTaken)
                $0.addAppSample(second, at: secondTaken)
            }
            return AppRates(
                byName: appRates(from: first, to: second, seconds: Double(limits.rateSpacingMilliseconds) / 1_000),
                failed: false, permission: false)
        } catch {
            let permission = (error as? ReadError) == .permissionDenied
            return AppRates(byName: [:], failed: true, permission: permission)
        }
    }

    func readConnections(listing: [InventoryProcess]) async -> NamedConnections {
        let ids = listing.map(\.id)
        do {
            let list = try await connectionsReader.connections(for: ids)
            return NamedConnections(byName: grouped(list, listing: listing), failed: false)
        } catch {
            return NamedConnections(byName: [:], failed: true)
        }
    }

    private func resolvedSample(listing: [InventoryProcess]) async throws -> [ResolvedAppTraffic] {
        let sample = try await apps.sample()
        let byPid = Dictionary(listing.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        return sample.compactMap { row in
            guard let process = byPid[row.pid], let startedAt = process.startedAt else { return nil }
            return ResolvedAppTraffic(
                name: process.name, startedAt: startedAt, owner: process.owner, isSystem: process.isSystem,
                receivedBytes: row.receivedBytes, sentBytes: row.sentBytes)
        }
    }

    private func appRates(
        from first: [ResolvedAppTraffic], to second: [ResolvedAppTraffic], seconds: Double
    ) -> [String: (receive: Double, send: Double)] {
        guard seconds > 0 else { return [:] }
        var before: [String: ResolvedAppTraffic] = [:]
        for process in first { before[key(process)] = process }
        var totals: [String: (UInt64, UInt64)] = [:]
        for process in second {
            guard let start = before[key(process)] else { continue }
            let name = rowName(process)
            let current = totals[name] ?? (0, 0)
            totals[name] = (
                current.0 + byteRise(start.receivedBytes, process.receivedBytes),
                current.1 + byteRise(start.sentBytes, process.sentBytes)
            )
        }
        return totals.mapValues { (Double($0.0) / seconds, Double($0.1) / seconds) }
    }

    private func grouped(_ list: ConnectionList, listing: [InventoryProcess]) -> [String: ProcessConnections] {
        var result: [String: ProcessConnections] = [:]
        for process in listing {
            let name = process.ownerName
            let next = list.byProcess[process.id] ?? .sockets([])
            result[name] = merge(result[name], next)
        }
        return result
    }

    private func merge(_ current: ProcessConnections?, _ next: ProcessConnections) -> ProcessConnections {
        if case .notShown = next { return .notShown }
        if case .notShown = current { return .notShown }
        let left: [NetworkConnection]
        if case .sockets(let sockets) = current { left = sockets } else { left = [] }
        let right: [NetworkConnection]
        if case .sockets(let sockets) = next { right = sockets } else { right = [] }
        return .sockets(left + right)
    }

    private func key(_ process: ResolvedAppTraffic) -> String {
        "\(process.name)-\(Int(process.startedAt.timeIntervalSince1970))"
    }

    private func rowName(_ process: ResolvedAppTraffic) -> String {
        if case .app(let name, _) = process.owner { return name }
        return process.name
    }

    private func rise(_ start: UInt64, _ end: UInt64) -> Double {
        Double(byteRise(start, end))
    }

    private func byteRise(_ start: UInt64, _ end: UInt64) -> UInt64 {
        end >= start ? end - start : 0
    }
}

extension InventoryProcess {
    var ownerName: String {
        if case .app(let name, _) = owner { return name }
        return name
    }
}

struct LiveRate {
    var receive: Double?
    var send: Double?
    var failed: Bool
    var permission: Bool
}

struct AppRates {
    var byName: [String: (receive: Double, send: Double)]
    var failed: Bool
    var permission: Bool
}

struct NamedConnections {
    var byName: [String: ProcessConnections]
    var failed: Bool
}
