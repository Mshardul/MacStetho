import Foundation
import MacStethoCollector
import MacStethoSettings

extension BackgroundModel {
    /// Does what the user asked. The app handles quitting and opening System Settings itself.
    public func send(_ command: Command) {
        switch command {
        case .setOnboardingChoice(let item, let isOn): draft[item] = isOn
        case .finishOnboarding: finishOnboarding()
        case .skipOnboarding: change { $0.onboarded = true }
        case .setMonitoring(let isOn): setMonitoring(isOn)
        case .setOpenAtLogin(let isOn): startAtLogin(isOn)
        case .setGreyIcon(let isOn): change { $0.greyIcon = isOn }
        case .setAlertType(let kind, let isOn): setAlert(kind, isOn)
        default: sendAnswer(command)
        }
    }

    private func sendAnswer(_ command: Command) {
        switch command {
        case .muteToday(let id): mute(id, until: Self.nextMidnight(after: now()))
        case .undoMute(let id), .unmute(let id): mute(id, until: nil)
        case .answerLoginAtClose(let yes): answerLoginAtClose(yes)
        case .dismissCloseNotice: answered { $0.closeNoticeShown = true }
        case .answerAlertsAsk(let yes): answerAlerts(yes)
        case .openProblem(let id): open(problem: id)
        default: break
        }
    }

    private func open(problem id: String) {
        if id == ProblemJudge.diskID {
            scan?.send(.select(.scan))
        } else if id.hasPrefix(Problem.newStartupPrefix) {
            scan?.openStartup(picking: String(id.dropFirst(Problem.newStartupPrefix.count)))
        } else {
            scan?.send(.select(.processor))
        }
    }

    // MARK: - Choices

    var background: BackgroundChoices { scan?.choices.current.background ?? BackgroundChoices() }
    var slowSeconds: Int { scan?.settings.background.slowSeconds ?? BackgroundLimits.default.slowSeconds }

    func change(_ edit: @escaping @Sendable (inout BackgroundChoices) -> Void) {
        scan?.choices.setBackground(edit)
        pending.append(
            Task {
                await scan?.waitForChoices()
                syncRules()
            })
    }

    func syncRules() {
        let choices = background
        var kinds = Set<Problem.Kind>()
        if choices.alertDiskFull { kinds.insert(.diskFull) }
        if choices.alertStuckApp { kinds.insert(.stuckApp) }
        if choices.alertNewStartup { kinds.insert(.newStartup) }
        rules.set(muted: choices.mutedUntil, enabled: kinds)
    }

    private func finishOnboarding() {
        let monitoring = draft[.monitoring] ?? false
        let atLogin = monitoring && (draft[.login] ?? false)
        let alerts = draft[.alerts] ?? false
        if atLogin { startAtLogin(true) }
        change {
            $0.onboarded = true
            $0.monitoring = monitoring
            $0.alertDiskFull = alerts
            $0.alertStuckApp = alerts
            $0.alertNewStartup = alerts
        }
        if alerts { askMacOS() }
    }

    private func setMonitoring(_ isOn: Bool) {
        change { $0.monitoring = isOn }
        if !isOn { startAtLogin(false) }
    }

    private func startAtLogin(_ isOn: Bool) {
        try? loginControl.set(isOn)
        login = loginControl.state
    }

    private func setAlert(_ kind: Problem.Kind, _ isOn: Bool) {
        change {
            switch kind {
            case .diskFull: $0.alertDiskFull = isOn
            case .stuckApp: $0.alertStuckApp = isOn
            case .newStartup: $0.alertNewStartup = isOn
            }
        }
    }

    private func mute(_ id: String, until: Date?) {
        let current = now()
        change {
            $0.mutedUntil = $0.mutedUntil.filter { $0.value > current }
            $0.mutedUntil[id] = until
        }
    }

    private func answerLoginAtClose(_ yes: Bool) {
        if yes {
            startAtLogin(true)
            change { $0.monitoring = true }
        }
        answered { $0.askedLoginAtClose = true }
    }

    private func answered(_ edit: @escaping @Sendable (inout BackgroundChoices) -> Void) {
        closeDialog = nil
        closeWindowNow = true
        change { choices in
            choices.closeNoticeShown = true
            edit(&choices)
        }
    }

    private func answerAlerts(_ yes: Bool) {
        asksAboutAlerts = false
        change {
            $0.askedAlertsAtProblem = true
            if yes {
                $0.alertDiskFull = true
                $0.alertStuckApp = true
                $0.alertNewStartup = true
            }
        }
        if yes { askMacOS() }
    }

    private func askMacOS() {
        pending.append(Task { permission = await permissions.request() })
    }

    // MARK: - Words

    static func alertRows(_ choices: BackgroundChoices) -> [BackgroundContent.AlertRow] {
        [
            .init(
                kind: .diskFull, name: "Disk almost full", note: "Saving files may start to fail.",
                isOn: choices.alertDiskFull),
            .init(
                kind: .stuckApp, name: "An app is stuck", note: "High processor use that does not stop.",
                isOn: choices.alertStuckApp),
            .init(
                kind: .newStartup, name: "Something new starts with your Mac",
                note: "A new login or background item.", isOn: choices.alertNewStartup),
            .init(kind: nil, name: "A new version is ready", note: "Not built yet.", isOn: false),
        ]
    }

    func mutedRows(_ choices: BackgroundChoices) -> [BackgroundContent.MutedRow] {
        let current = now()
        return choices.mutedUntil.filter { $0.value > current }.keys.sorted().map {
            BackgroundContent.MutedRow(id: $0, name: AlertWords.problemName(id: $0))
        }
    }

    /// The next midnight in the user's own calendar.
    static func nextMidnight(after date: Date) -> Date {
        let calendar = Calendar.current
        return calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: date))
            ?? date.addingTimeInterval(86_400)
    }
}
