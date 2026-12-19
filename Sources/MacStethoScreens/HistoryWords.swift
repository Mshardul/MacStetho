import Foundation
import MacStethoHistory

/// The words of the History tab. Nothing here says that other programs cannot read the history.
enum HistoryWords {
    /// What the doctor says in the right panel.
    struct Doctor {
        let title: String
        let text: String
        let mood: Mood
        let clear: Bool
    }

    static let storage = "Encrypted, readable only by you, left out of backups when macOS allows."

    static func doctor(_ state: HistoryContent.State, count: Int, needed: Int) -> Doctor {
        switch state {
        case .saved where count < needed: justAStart(count: count, needed: needed)
        case .saved, .askingToClear:
            Doctor(
                title: "What I keep",
                text: "The numbers of each checkup, so I can show how things change.\n\(storage)", mood: .content,
                clear: true)
        case .nothingSaved:
            Doctor(
                title: "I have not saved anything yet",
                text: "Run a checkup and I will keep its numbers here, so I can show how things change.",
                mood: .content, clear: false)
        case .off:
            Doctor(
                title: "History is off",
                text: "I am not saving new checkups. What I saved before stays.\nTurn it on in Settings, General.",
                mood: .content, clear: true)
        case .cleared:
            Doctor(
                title: "History cleared",
                text: "All saved checkups on this Mac are gone, including any set-aside files.\n"
                    + "I will start again at the next checkup.",
                mood: .content, clear: false)
        case .notAvailableNow, .olderSetAside, .pausedUntilCleared, .savingStopped: trouble(state)
        }
    }

    /// When the history could not be used as usual. The doctor looks puzzled.
    private static func trouble(_ state: HistoryContent.State) -> Doctor {
        switch state {
        case .notAvailableNow:
            Doctor(
                title: "I cannot open my notes",
                text: "The Keychain is locked. I will try again at the next checkup.\nNothing was changed.",
                mood: .puzzled, clear: false)
        case .olderSetAside:
            Doctor(
                title: "I could not read my older notes",
                text: "I kept the old file and started a new history. Nothing was deleted.", mood: .puzzled,
                clear: true)
        case .pausedUntilCleared:
            Doctor(
                title: "I paused my notes",
                text: "I could not read my history again, and I already set three older ones aside.\n"
                    + "I left this one alone. Clear history to start again.",
                mood: .puzzled, clear: true)
        default:
            Doctor(
                title: "I stopped saving",
                text: "One checkup is bigger than the size limit in the settings file, so I cannot save more.",
                mood: .puzzled, clear: true)
        }
    }

    private static func justAStart(count: Int, needed: Int) -> Doctor {
        let more = needed - count
        let saved = count == 1 ? "One checkup is saved." : "\(count) checkups are saved."
        let run = more == 1 ? "Run one more" : "Run \(more) more"
        return Doctor(
            title: "Just a start", text: "\(saved)\n\(run) and I will draw the line.", mood: .content, clear: true)
    }

    static func subtitle(_ state: HistoryContent.State, summary: HistorySummary, now: Date, calendar: Calendar)
        -> String
    {
        switch state {
        case .notAvailableNow: return "Nothing was changed."
        case .pausedUntilCleared: return "Nothing is being saved."
        case .cleared: return "Cleared just now."
        case .nothingSaved: return "Nothing has been saved yet."
        default:
            guard summary.pointCount > 0, let oldest = summary.oldest else { return "Nothing has been saved yet." }
            let days = max(calendar.dateComponents([.day], from: oldest, to: now).day ?? 1, 1)
            let checkups = summary.pointCount == 1 ? "1 checkup" : "\(summary.pointCount) checkups"
            let span = days == 1 ? "1 day" : "\(days) days"
            return "\(checkups) over \(span), \(String(format: "%.1f", Double(summary.bytes) / 1_000_000)) MB kept."
        }
    }

    static func calendar(_ timeZone: TimeZone) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return calendar
    }

    static func time(_ date: Date, now: Date, calendar: Calendar, timeZone: TimeZone) -> String {
        let clock = Format.date(date, "HH:mm", in: timeZone)
        let days =
            calendar.dateComponents(
                [.day], from: calendar.startOfDay(for: date), to: calendar.startOfDay(for: now)
            ).day ?? 0
        switch days {
        case ..<1: return "Today, \(clock)"
        case 1: return "Yesterday, \(clock)"
        default: return "\(days) days ago, \(clock)"
        }
    }

    /// One line of the numbers a checkup read, leaving out what it could not read.
    static func summary(of point: HistoryPoint) -> String {
        var parts: [String] = []
        if let busiest = point.value(check: "processor", name: "busiestPercent") {
            parts.append("Processor \(Format.percent(busiest)) busiest")
        }
        if let used = point.value(check: "memory", name: "usedBytes") {
            if let total = point.value(check: "memory", name: "totalBytes") {
                let amount = Format.memoryAmount(used).replacingOccurrences(of: " GB", with: "")
                parts.append("memory \(amount) of \(Format.memoryGigabytes(total, .toNearestOrAwayFromZero)) GB")
            } else {
                parts.append("memory \(Format.memoryAmount(used))")
            }
        }
        if let swap = point.value(check: "memory", name: "swapUsedBytes") {
            parts.append("swap \(Format.memoryAmount(swap))")
        }
        guard !parts.isEmpty else { return "No numbers were read." }
        return parts.joined(separator: ", ")
    }
}
