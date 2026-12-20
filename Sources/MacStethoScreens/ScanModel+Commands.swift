/// What the commands that change the ignore list and the history do.
extension ScanModel {
    func changeIgnoreList(_ command: Command) {
        switch command {
        case .ignore(let id): ignore(id)
        case .stopIgnoring(let id): ignored.stopIgnoring(id: id)
        case .retryList: ignored.load()
        default: ignored.startNew()
        }
    }

    private func ignore(_ id: String) {
        guard let found = lastRun?.find(id) else { return }
        ignored.ignore(found.finding, checkID: found.checkID, date: now())
    }

    func changeHistory(_ command: Command) {
        switch command {
        case .setKeepHistory(let keep): choices.setKeepHistory(keep)
        case .askToClearHistory: history.ask(true)
        case .clearHistory: history.clear(keepDays: settings.history.keepDays)
        default: history.ask(false)
        }
    }
}
