import MacStethoCore

/// The words of a ready Processor or Memory page.
extension ResourceSource {
    typealias Advice = ResourcePageContent.Advice

    var title: String {
        kind == .processor ? processorTitle : memoryTitle
    }

    var subtitle: String {
        if kind == .memory, finding("memory.swap") != nil, let used = memoryUsed, let swap = reading("swapUsedBytes") {
            return "\(used), \(Format.memoryAmount(swap)) moved to disk."
        }
        return age
    }

    var advice: Advice {
        if shown.isEmpty { return isAllIgnored ? ignoredAdvice : calmAdvice }
        return kind == .processor ? processorAdvice : memoryAdvice
    }

    private var processorTitle: String {
        let busy = reading("wholeMacPercent").map { Format.percent($0) }
        switch shown.count {
        case 0 where isAllIgnored: return busy.map { "Processor: \($0) in use" } ?? "Processor"
        case 0: return busy.map { "Processor: calm at \($0)" } ?? "Processor: calm"
        default:
            let amount = shown.count == 1 ? "one thing" : "\(shown.count) things"
            switch mix {
            case .stuck: return "Processor: \(amount) stuck"
            case .leftBehind: return "Processor: \(amount) left behind"
            case .both: return "Processor: \(shown.count) things need a look"
            }
        }
    }

    /// What kind of findings the processor page shows: stuck ones, helpers left behind, or both.
    private enum Mix { case stuck, leftBehind, both }

    private var mix: Mix {
        let left = shown.count { $0.id.hasPrefix("processor.leftover.") }
        if left == 0 { return .stuck }
        return left == shown.count ? .leftBehind : .both
    }

    private var memoryTitle: String {
        if let swap = finding("memory.swap") {
            return swap.level == .serious ? "Memory: swapping heavily" : "Memory: swapping"
        }
        if let pressure = finding("memory.pressure") {
            return pressure.level == .serious ? "Memory: under heavy pressure" : "Memory: under pressure"
        }
        return memoryUsed.map { "Memory: \($0)" } ?? "Memory"
    }

    private var calmAdvice: Advice {
        if kind == .processor {
            return Advice(
                title: "All quiet",
                text: "Nothing stayed high in my checks.\nShort bursts are normal and I do not count them.")
        }
        return Advice(
            title: "All quiet",
            text: "Your Mac has enough memory for what is open.\nLittle has been moved to disk.")
    }

    private var ignoredAdvice: Advice {
        Advice(title: "Warning ignored", text: "You asked me to leave it alone. It is marked in the list.")
    }

    private var processorAdvice: Advice {
        let row = shown.count == 1 ? rows.first { findingID(of: $0) == shown[0].id } : nil
        guard let row else {
            let one = shown.count == 1
            let title =
                switch mix {
                case .stuck: one ? "One thing is stuck" : "\(shown.count) things are stuck"
                case .leftBehind: one ? "One thing was left behind" : "\(shown.count) things were left behind"
                case .both: "\(shown.count) things need a look"
                }
            return Advice(title: title, text: "The first is at the top of the list.\nClick one to see more.")
        }
        if mix == .leftBehind, let app = row.ownerName {
            return Advice(
                title: "One thing was left behind",
                text: "\(row.name) is still using the processor, though \(app) is closed.\n"
                    + "This drains the battery.\nClick it to see more.")
        }
        if row.ownerIsRunning == false, let app = row.ownerName {
            return Advice(
                title: "One thing is stuck",
                text: "\(row.name) kept the processor busy, though \(app) is closed.\n"
                    + "This drains the battery and warms the Mac.\nClick it to see more.")
        }
        return Advice(
            title: "One thing is stuck",
            text: "\(row.name) stayed high in every one of my checks.\nClick it to see more.")
    }

    private var memoryAdvice: Advice {
        var paragraphs: [String] = []
        if let swap = finding("memory.swap") {
            let full = swap.level == .serious
            paragraphs.append(
                "Your Mac is using the disk as extra memory, "
                    + (full ? "which makes everything slow." : "which is slower."))
        } else if let pressure = finding("memory.pressure") {
            paragraphs.append(pressure.explanation)
        }
        let servers = shown.filter { $0.id.hasPrefix("memory.devServer.") }
        if let server = servers.first {
            paragraphs.append(server.explanation)
            if servers.count > 1 { paragraphs.append("I found \(servers.count - 1) more like it.") }
            paragraphs.append("Click it to see more.")
        }
        return Advice(title: memoryAdviceTitle, text: paragraphs.joined(separator: "\n"))
    }

    private var memoryAdviceTitle: String {
        if let swap = finding("memory.swap") {
            return swap.level == .serious ? "Memory is full" : "Memory is tight"
        }
        if let pressure = finding("memory.pressure") { return pressure.title }
        return "A server has been running a long time"
    }
}
