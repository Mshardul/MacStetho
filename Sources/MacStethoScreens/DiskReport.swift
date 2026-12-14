import MacStethoCore

/// What the disk check's result means for the home screen.
struct DiskReport {
    private static let alone = "It is the only thing I can check so far."
    private static let unchecked = "I could not check your disk"

    let part: MapPart
    let title: String
    let speech: Speech

    init(results: CheckupResults, disabled: Bool) {
        if disabled {
            self = .switchedOff
            return
        }
        let result = results.results.first { $0.checkID == "diskSpace" }
        switch result?.outcome {
        case .checked(let findings):
            self = .checked(level: findings.first?.level, readings: result?.readings ?? [])
        case .couldNotCheck(let reason):
            self = .couldNotCheck(reason)
        case nil:
            self = .couldNotCheck(.failed)
        }
    }

    private init(state: PartState, value: String, title: String, speech: Speech, offersAccess: Bool = false) {
        part = MapPart(area: .disk, state: state, value: value, offersAccess: offersAccess)
        self.title = title
        self.speech = speech
    }

    private static var switchedOff: DiskReport {
        DiskReport(
            state: .switchedOff, value: "", title: "Nothing was checked",
            speech: Speech(
                headline: "There is nothing to look at.",
                body: "The disk check is switched off in your settings file."))
    }

    private static func checked(level: Level?, readings: [Metric]) -> DiskReport {
        let value = space(from: readings)
        switch level {
        case nil:
            return DiskReport(
                state: .healthy, value: value, title: "Your disk is in good health",
                speech: Speech(headline: "Your disk looks fine.", body: alone))
        case .needsAttention:
            return DiskReport(
                state: .strained, value: value, title: "Your disk needs care",
                speech: Speech(
                    headline: "Your disk is running low.", body: "Updates and large files need room. \(alone)"))
        case .serious:
            return DiskReport(
                state: .critical, value: value, title: "Your disk needs care",
                speech: Speech(
                    headline: "Your disk is almost full.",
                    body: "macOS may be unable to update, and apps may fail to save. \(alone)"))
        }
    }

    private static func couldNotCheck(_ reason: CouldNotCheckReason) -> DiskReport {
        let refused = reason == .permissionDenied
        let body = refused ? "Allow access, then check again." : "Try again. Nothing was changed."
        return DiskReport(
            state: .couldNotCheck, value: refused ? "No disk access" : "Not read", title: unchecked,
            speech: Speech(headline: "\(unchecked).", body: body), offersAccess: refused)
    }

    private static func space(from readings: [Metric]) -> String {
        guard let free = readings.first(where: { $0.name == "freeBytes" }),
            let total = readings.first(where: { $0.name == "totalBytes" })
        else { return "" }
        return Format.diskSpace(freeBytes: free.value, totalBytes: total.value)
    }
}
