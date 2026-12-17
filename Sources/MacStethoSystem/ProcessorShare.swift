import Foundation
import MacStethoCore

/// One process's share of a core over one interval between two snapshots.
struct ProcessShare {
    let process: ProcessSnapshot
    /// Percent of one core over the interval.
    let percent: Double
}

/// Turns total processor time in consecutive snapshots into shares of a core.
enum ProcessorShare {
    /// Each process in `later` with its share of a core since `earlier`, taken `seconds` before.
    ///
    /// A process matches only if its number and start time are the same in both, so a reused number does
    /// not borrow another's time. A process missing from `earlier` counts all its time only if it started
    /// after `earlierTakenAt`; otherwise its share cannot be told and it is left out of this sample.
    static func shares(
        from earlier: [ProcessSnapshot], to later: [ProcessSnapshot], seconds: Double, earlierTakenAt: Date
    ) -> [ProcessShare] {
        guard seconds > 0 else { return [] }
        let before = Dictionary(earlier.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        return later.compactMap { process -> ProcessShare? in
            let baseline: Double
            if let match = before[process.id], match.startedAt == process.startedAt {
                baseline = match.cpuSeconds
            } else if process.startedAt >= earlierTakenAt {
                baseline = 0
            } else {
                return nil
            }
            let used = max(process.cpuSeconds - baseline, 0)
            return ProcessShare(process: process, percent: used / seconds * 100)
        }
    }

    /// The same at most `limit` processes in every sample: the highest sum of shares across all samples,
    /// then most memory.
    ///
    /// A process is its number and start time, so a reused number is a different process. Keeping one set
    /// across samples lets a check follow each process from the first sample to the last.
    /// Listening ports are read once, at the end, for the chosen processes only.
    static func busiest(_ samples: [[ProcessShare]], limit: Int) -> [[ProcessReading]] {
        var totals: [ProcessKey: Double] = [:]
        var memory: [ProcessKey: Int64] = [:]
        for share in samples.joined() {
            let key = ProcessKey(share.process)
            totals[key, default: 0] += share.percent
            memory[key] = share.process.memoryBytes
        }
        let ranked = totals.keys.sorted {
            (totals[$0, default: 0], memory[$0, default: 0], $1.id, $1.startedAt)
                > (totals[$1, default: 0], memory[$1, default: 0], $0.id, $0.startedAt)
        }
        let ports = Dictionary(uniqueKeysWithValues: ranked.prefix(limit).map { ($0, LibProc.listeningPorts($0.id)) })
        return samples.map { sample in
            sample.compactMap { share in
                ports[ProcessKey(share.process)].map {
                    share.process.reading(processorPercent: share.percent, listeningPorts: $0)
                }
            }
        }
    }
}

/// One process across samples: its number and start time together.
private struct ProcessKey: Hashable {
    let id: Int32
    let startedAt: Date

    init(_ process: ProcessSnapshot) {
        id = process.id
        startedAt = process.startedAt
    }
}
