import Foundation
import MacStethoCore

@MainActor
extension NetworkContent {
    static func rows(
        ledger: DayLedger, keeper: NetworkKeeper, findings: [Finding]
    ) -> [NetworkPageContent.Row] {
        let flagged = Set(findings.map { String($0.id.dropFirst("network.leftover.".count)) })
        let top = ledger.rows.map { $0.receivedBytes + $0.sentBytes }.max() ?? 0
        let busiest = keeper.ratesByName.max { left, right in
            (left.value.receive + left.value.send) < (right.value.receive + right.value.send)
        }?.key
        return ledger.rows.map { row in
            let total = row.receivedBytes + row.sentBytes
            return NetworkPageContent.Row(
                id: row.name, name: row.name, note: note(row, busiest: busiest, rates: keeper.ratesByName),
                value: NetworkWords.bytes(total), percent: top == 0 ? 0 : Double(total) / Double(top) * 100,
                tone: flagged.contains(row.name) ? .warning : .normal)
        }
    }

    static func emptyMessage(rows: [NetworkPageContent.Row], failed: CouldNotCheckReason?, keeper: NetworkKeeper)
        -> String?
    {
        if let failed {
            return "Could not check. \(NetworkWords.couldNotRead(permission: failed == .permissionDenied))"
        }
        if keeper.liveFailed, rows.isEmpty {
            return "Could not check. \(NetworkWords.couldNotRead(permission: keeper.livePermission))"
        }
        if keeper.appsFailed, rows.isEmpty {
            return "Could not check. \(NetworkWords.couldNotRead(permission: keeper.appsPermission))"
        }
        if keeper.ready, rows.isEmpty { return NetworkWords.noTraffic }
        return nil
    }

    static func advice(
        _ input: NetworkPageInput, checked: Bool, failed: CouldNotCheckReason?
    ) -> ResourcePageContent.Advice {
        if let failed { return failedAdvice(failed) }
        let findings = shownFindings(
            input.run?.result(for: "network"), leftover: input.leftoverFindings, hidden: input.hidden)
        if let finding = findings.first {
            return ResourcePageContent.Advice(title: "A helper kept using the network", text: leftoverText(finding))
        }
        if !checked { return uncheckedAdvice }
        let ledger = input.keeper.ledger.snapshot
        let rows = rows(ledger: ledger, keeper: input.keeper, findings: findings)
        if rows.isEmpty { return emptyAdvice }
        return healthyAdvice(input, rows: rows)
    }

    private static func failedAdvice(_ failed: CouldNotCheckReason) -> ResourcePageContent.Advice {
        ResourcePageContent.Advice(
            title: "I could not check the network",
            text: "\(NetworkWords.couldNotRead(permission: failed == .permissionDenied))\n\(NetworkWords.unchanged)")
    }

    private static var uncheckedAdvice: ResourcePageContent.Advice {
        ResourcePageContent.Advice(
            title: "I have not checked the network yet",
            text:
                "Run a checkup and I will judge what I see. I can already show who used the network today.\n"
                + NetworkWords.privacy)
    }

    private static var emptyAdvice: ResourcePageContent.Advice {
        ResourcePageContent.Advice(
            title: "No network use today", text: "\(NetworkWords.noTraffic)\n\(NetworkWords.privacy)")
    }

    private static func healthyAdvice(_ input: NetworkPageInput, rows: [NetworkPageContent.Row])
        -> ResourcePageContent.Advice
    {
        let incomplete = input.keeper.ledger.snapshot.isIncomplete(at: input.now) || !input.monitoring
        let most = rows[0].name
        var text =
            incomplete || !input.monitoring
            ? "\(most) used the most of what I recorded today."
            : "\(most) used the most today."
        if !input.monitoring {
            text += "\n\(NetworkWords.monitoringOff)"
        } else if incomplete {
            text += "\n\(NetworkWords.incomplete)"
        }
        return ResourcePageContent.Advice(title: "Who used the network", text: "\(text)\n\(NetworkWords.privacy)")
    }

    static func detail(_ input: NetworkPageInput, ledger: DayLedger, findings: [Finding]) -> ResourcePageContent
        .Detail?
    {
        guard let id = input.keeper.picked, let row = ledger.rows.first(where: { $0.name == id }) else { return nil }
        let leftover = findings.contains { $0.id == "network.leftover.\(id)" }
        return ResourcePageContent.Detail(
            title: row.name, tag: leftover ? "Left behind" : nil, tagTone: leftover ? .warning : .normal,
            why: leftover ? leftoverWhy(row) : "This app used the network today.",
            note: leftover ? leftoverNote(row) : "", facts: facts(row, keeper: input.keeper),
            isSystem: row.isSystem, links: [.showInProcesses(name: row.processNames.first ?? row.name, startedAt: nil)])
    }

    private static func note(
        _ row: DayLedgerRow, busiest: String?, rates: [String: (receive: Double, send: Double)]
    ) -> String {
        if let closed = row.bytesWhileClosed, closed > 0, let open = row.bytesWhileOpen {
            return NetworkWords.splitNote(open: open, closed: closed)
        }
        if row.name == busiest, let rate = rates[row.name] {
            return rate.send > rate.receive ? "uploading now" : "downloading now"
        }
        return "today"
    }

    private static func facts(_ row: DayLedgerRow, keeper: NetworkKeeper) -> [ResourcePageContent.Fact] {
        var items = [
            ResourcePageContent.Fact(label: "Belongs to", value: belongs(row)),
            ResourcePageContent.Fact(
                label: "Bytes today", value: NetworkWords.bytes(row.receivedBytes + row.sentBytes)),
        ]
        if let open = row.bytesWhileOpen, let closed = row.bytesWhileClosed, closed > 0 {
            items.append(ResourcePageContent.Fact(label: "While open", value: NetworkWords.about(open)))
            items.append(ResourcePageContent.Fact(label: "While closed", value: NetworkWords.about(closed)))
        }
        items.append(ResourcePageContent.Fact(label: "Sent", value: NetworkWords.bytes(row.sentBytes)))
        items.append(ResourcePageContent.Fact(label: "Received", value: NetworkWords.bytes(row.receivedBytes)))
        items += connectionFacts(keeper.connections[row.name], failed: keeper.connectionsFailed)
        return items
    }

    private static func connectionFacts(_ connections: ProcessConnections?, failed: Bool) -> [ResourcePageContent.Fact]
    {
        if failed { return [ResourcePageContent.Fact(label: "Connections", value: "not shown")] }
        guard let connections else { return [] }
        switch connections {
        case .notShown:
            return [ResourcePageContent.Fact(label: "Connections", value: "not shown")]
        case .sockets(let sockets):
            let shown = sockets.filter { !$0.remoteAddress.isEmpty }
            if shown.isEmpty {
                return [ResourcePageContent.Fact(label: "Connections", value: "No connection right now.")]
            }
            return shown.enumerated().map { index, socket in
                ResourcePageContent.Fact(
                    label: "Connection \(index + 1)", value: "\(socket.remoteAddress):\(socket.remotePort)")
            }
        }
    }

    private static func belongs(_ row: DayLedgerRow) -> String {
        if row.ownerIsRunning == false { return "\(row.name), closed" }
        return row.name
    }

    private static func leftoverWhy(_ row: DayLedgerRow) -> String {
        let helper = row.processNames.first { $0 != row.name } ?? row.name
        return "\(helper) downloaded while \(row.name) was closed."
    }

    private static func leftoverNote(_ row: DayLedgerRow) -> String {
        let closed = NetworkWords.about(row.bytesWhileClosed ?? 0)
        let today = NetworkWords.bytes(row.receivedBytes + row.sentBytes)
        return "\(closed) of today's \(today) was while the app was closed."
    }

    private static func leftoverText(_ finding: Finding) -> String {
        finding.explanation
    }
}
