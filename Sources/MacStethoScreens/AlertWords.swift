import Foundation
import MacStethoCollector

/// What each alert says. Names and numbers come from the Mac, but never a path or the contents of a file.
public enum AlertWords {
    /// What a muted problem is called in Settings, worked out from its id. The id holds a name and a time.
    static func problemName(id: String) -> String {
        if id == ProblemJudge.diskID { return "Disk almost full" }
        if id.hasPrefix(Problem.newStartupPrefix) { return "Something new starts with your Mac" }
        let prefix = "processor.stuck."
        guard id.hasPrefix(prefix), let dot = id.lastIndex(of: ".") else { return "A problem" }
        let name = id.dropFirst(prefix.count).prefix(upTo: dot)
        return name.isEmpty ? "An app is stuck" : "\(name) is stuck"
    }

    /// The title, text and picture of the alert for one problem. `freeBytes` is the free disk space, if known.
    public static func message(
        for problem: Problem, freeBytes: Int64?, now: Date, moodFollows: Bool = true
    ) -> AlertMessage {
        let mood = Mood.worried.shown(following: moodFollows)
        switch problem.kind {
        case .diskFull:
            let left = freeBytes.map { "\(Format.gigabytes(Double($0), .down)) GB left. " } ?? ""
            return AlertMessage(
                id: problem.id, title: "Disk almost full", text: left + "Saving files may start to fail.",
                moodName: mood.rawValue)
        case .stuckApp:
            let minutes = max(Int(now.timeIntervalSince(problem.since) / 60), 1)
            let name = problem.subject ?? "An app"
            return AlertMessage(
                id: problem.id, title: "\(name) is stuck",
                text: "It has kept the processor busy for \(minutes) minutes. Your battery is draining.",
                moodName: mood.rawValue)
        case .newStartup:
            let name = problem.subject ?? "An item"
            let text =
                if let owner = problem.ownerName, !owner.isEmpty {
                    "\(owner) added \(name)."
                } else {
                    "\(name) now starts on its own."
                }
            return AlertMessage(
                id: problem.id, title: "Something new starts with your Mac", text: text, moodName: mood.rawValue)
        }
    }
}
