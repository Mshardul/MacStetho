import Foundation
import MacStethoCore

/// The shareable report. It takes its words from the code, its numbers from report lines
/// and one text from the Mac: the chip's name.
public enum HealthReport {
    /// What one report is built from.
    public struct Input: Sendable {
        /// The results of the last checkup.
        public var results: CheckupResults
        /// The checks of that checkup, switched off ones included.
        public var checks: [any Check]
        /// Ids of the checks that were switched off.
        public var disabled: Set<String>
        /// When the checks ran, or nil if none did.
        public var checkedAt: Date?
        /// The chip and memory, or nil if they could not be read.
        public var machine: Machine?
        /// How many findings are hidden, or nil if the ignore list cannot be read.
        public var ignored: Int?
        /// The time zone the check time is written in.
        public var timeZone: TimeZone
        /// What MacStetho itself costs the Mac, or nil if the background collector has not measured it.
        public var app: AppCost?
        /// How many sleep-hold findings are active. Names stay out.
        public var sleepHolds: Int

        /// What one report is built from.
        public init(
            results: CheckupResults, checks: [any Check], disabled: Set<String>, checkedAt: Date?,
            machine: Machine?, ignored: Int?, timeZone: TimeZone = .current, app: AppCost? = nil,
            sleepHolds: Int = 0
        ) {
            self.sleepHolds = sleepHolds
            self.app = app
            self.results = results
            self.checks = checks
            self.disabled = disabled
            self.checkedAt = checkedAt
            self.machine = machine
            self.ignored = ignored
            self.timeZone = timeZone
        }
    }

    private static let labelWidth = 13

    /// The report as it is shown, copied and saved.
    public static func text(_ input: Input) -> String {
        var lines = [
            "MacStetho health report",
            "Ask: rank the fixes, give risk and how to undo each.",
            "Say \"not sure\" where data is missing.",
            "",
            row("Checked", checked(input)),
            row("Machine", input.machine.map(machine) ?? "could not be read"),
        ]
        lines += input.results.results.flatMap(\.report).map { line in
            var text = said(line.parts)
            if "\(line.label)" == "Battery", input.sleepHolds > 0 {
                text += ", \(input.sleepHolds) sleep hold"
                if input.sleepHolds != 1 { text += "s" }
            }
            return row("\(line.label)", text)
        }
        lines += ["", row("Not checked", notChecked(input)), row("Ignored", ignored(input.ignored))]
        if let app = input.app { lines.append(row("MacStetho", own(app))) }
        return lines.joined(separator: "\n")
    }

    /// What the app itself costs the Mac. Numbers only, about MacStetho and not about the user's Mac.
    private static func own(_ app: AppCost) -> String {
        let memory = app.memoryBytes.map { "memory \(Format.memoryAmount(Double($0)))" } ?? "memory not read"
        let processor = app.processorPercent.map { "processor \(Format.percent($0)) over the last hour" }
        return [memory, processor ?? "processor not read yet"].joined(separator: ", ")
    }

    private static func row(_ label: String, _ value: String) -> String {
        // A long label widens its own row and is never cut off.
        label.padding(toLength: max(labelWidth, label.count + 2), withPad: " ", startingAt: 0) + value
    }

    private static func checked(_ input: Input) -> String {
        guard let date = input.checkedAt else { return "nothing was run" }
        return Format.date(date, "yyyy-MM-dd HH:mm", in: input.timeZone)
    }

    private static func machine(_ machine: Machine) -> String {
        "\(machine.chip), \(Format.memoryGigabytes(machine.memoryBytes)) GB"
    }

    private static func said(_ parts: [ReportLine.Part]) -> String {
        parts.map { part in
            switch part {
            case .words(let words): "\(words)"
            case .gigabytes(let bytes, let rule): Format.gigabytes(bytes, rule)
            case .percent(let value): Format.percent(value)
            case .count(let value): "\(value)"
            case .memoryGigabytes(let bytes, let rule): Format.memoryGigabytes(bytes, rule)
            case .decimalGigabytes(let bytes): Format.decimalGigabytes(bytes)
            case .megabytesPerSecond(let rate): Format.megabytesPerSecond(rate)
            }
        }
        .joined(separator: " ")
    }

    private static func notChecked(_ input: Input) -> String {
        var groups = input.checks.compactMap { check in
            reason(check, input).map { "\(check.name) (\($0))" }
        }
        let built = Set(input.checks.map(\.area))
        let missing = Area.allCases.filter { !built.contains($0) }.map(\.rawValue)
        if !missing.isEmpty { groups.append("\(missing.joined(separator: ", ")) (not built yet)") }
        return groups.isEmpty ? "nothing" : groups.joined(separator: "; ")
    }

    /// Why a check has no result to show, or nil if it has one.
    private static func reason(_ check: any Check, _ input: Input) -> String? {
        if input.disabled.contains(check.id) { return "switched off" }
        switch input.results.results.first(where: { $0.checkID == check.id })?.outcome {
        case .checked: return nil
        case .couldNotCheck(.permissionDenied): return "no permission"
        case .couldNotCheck(.failed): return "failed"
        case .couldNotCheck(.unavailable), nil: return "could not be read"
        }
    }

    private static func ignored(_ count: Int?) -> String {
        // True both when the list cannot be read and while it is still being read.
        guard let count else { return "unknown (the ignore list has not been read)" }
        return "\(count) finding\(count == 1 ? "" : "s")"
    }
}
