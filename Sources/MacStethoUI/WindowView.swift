import MacStethoScreens
import SwiftUI

/// The app's window: side rail, title, the page and any dialog on top.
public struct WindowView: View {
    private let content: ScreenContent
    private let send: (Command) -> Void
    private let chooseFolder: @MainActor () -> String?

    /// The window showing `content`, telling `send` what the user asks for. `chooseFolder` asks the user for a
    /// folder and returns its name from the home folder, or nil if none was chosen. The window never reads the
    /// Mac itself, so the app passes it in.
    public init(
        content: ScreenContent, send: @escaping (Command) -> Void,
        chooseFolder: @escaping @MainActor () -> String? = { nil }
    ) {
        self.content = content
        self.send = send
        self.chooseFolder = chooseFolder
    }

    /// The window.
    public var body: some View {
        ZStack {
            HStack(spacing: 0) {
                SideRail(selected: content.page) { send(.select($0)) }
                main
            }
            .accessibilityHidden(content.showsCheckList || treatDialogOpen)
            if content.showsCheckList {
                CheckListDialog { send(.hideCheckList) }
            }
            if treatDialogOpen { TreatDialogs(treat: content.treat, send: send) }
            dialogs
        }
        .frame(width: Theme.windowSize.width, height: Theme.windowSize.height)
        .background { background }
        .ignoresSafeArea()
    }

    /// Whether the Prescription page's consent or "What happened" dialog is open.
    private var treatDialogOpen: Bool {
        content.page == .treat && TreatDialogs.isOpen(content.treat)
    }

    /// The one-time questions about checking in the background, one at a time.
    @ViewBuilder private var dialogs: some View {
        if let onboarding = content.background.onboarding {
            OnboardingDialog(content: onboarding, send: send)
        } else if let close = content.background.closeDialog {
            CloseDialogView(dialog: close, send: send)
        } else if let ask = content.background.alertsAsk {
            AlertsAskDialog(ask: ask, send: send)
        }
    }

    private var background: some View {
        EllipticalGradient(
            colors: [Theme.Palette.bgLit, Theme.Palette.bgDeep], center: UnitPoint(x: 0.5, y: 0.4),
            startRadiusFraction: 0, endRadiusFraction: 0.62)
    }

    private var main: some View {
        VStack(alignment: .leading, spacing: Theme.Space.large) {
            header
            page.frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .padding(.horizontal, Theme.Space.xxlarge)
        .padding(.vertical, Theme.Space.xlarge)
    }

    private var header: some View {
        HStack(alignment: .top, spacing: Theme.Space.large) {
            VStack(alignment: .leading, spacing: Theme.Space.xsmall) {
                Text("MacStetho").type(.display, 26, 800)
                Text(content.title).type(.display, 17, 700)
                Text(content.subtitle).type(.body, 14).foregroundStyle(Theme.Palette.textMute)
            }
            .foregroundStyle(Theme.Palette.textBright)
            Spacer()
            headerButton
        }
        .frame(height: 92, alignment: .top)
    }

    /// How far the checkup is, if one is running.
    private var progress: Double? {
        if case .checking(let progress) = content.phase { progress } else { nil }
    }

    @ViewBuilder private var headerButton: some View {
        if content.page == .scan {
            switch content.phase {
            case .welcome:
                EmptyView()
            case .checking:
                stopButton
            case .home:
                Button("Check again") { send(.start) }.buttonStyle(StethoButtonStyle(isFilled: false))
            }
        } else if [.processor, .memory].contains(content.page), progress != nil {
            stopButton
        } else if content.page == .treat, content.treat.step == .picking, content.treat.total != nil {
            Button(TreatWords.selectAllSafe) { send(.selectAllSafe) }
                .buttonStyle(StethoButtonStyle(isFilled: false))
                .disabled(!content.treat.canSelectAllSafe)
                .opacity(content.treat.canSelectAllSafe ? 1 : 0.4)
        } else if let reread {
            Button("Read again") { send(reread) }.buttonStyle(StethoButtonStyle(isFilled: false))
        }
    }

    /// What "Read again" asks for, on a page that holds a list it has read.
    private var reread: Command? {
        if content.page == .processes, content.processes.state == .ready { return .readProcesses }
        if content.page == .startup, content.startup.state == .ready { return .readStartup }
        if content.page == .battery { return .readBattery }
        if content.page == .network, content.network.showsReadAgain { return .readNetwork }
        return nil
    }

    private var stopButton: some View {
        Button("Stop") { send(.stop) }.buttonStyle(StethoButtonStyle(isFilled: false))
    }

    /// The Processor or Memory page, or the checkup's progress while one runs.
    @ViewBuilder private func resourcePage(_ page: ResourcePageContent) -> some View {
        if let progress {
            CheckingView(progress: progress)
        } else {
            ResourcePageView(content: page, mute: content.background.muteOffer, send: send)
        }
    }

    @ViewBuilder private var page: some View {
        switch content.page {
        case .scan: scanPage
        case .treat: TreatView(treat: content.treat, send: send)
        case .processor: resourcePage(content.processor)
        case .memory: resourcePage(content.memory)
        case .processes: ProcessesPageView(content: content.processes, send: send)
        case .startup: StartupPageView(content: content.startup, send: send)
        case .battery:
            if let progress {
                CheckingView(progress: progress)
            } else {
                BatteryPageView(content: content.battery, send: send)
            }
        case .network:
            if let progress {
                CheckingView(progress: progress)
            } else {
                NetworkPageView(content: content.network, send: send)
            }
        case .record: RecordView(tab: content.recordTab, history: content.history, report: content.report, send: send)
        case .settings:
            SettingsView(
                tab: content.settingsTab, general: content.general, background: content.background,
                ignored: content.ignored, projectFolders: content.projectFolders, chooseFolder: chooseFolder,
                send: send)
        default: NotBuiltView()
        }
    }

    @ViewBuilder private var scanPage: some View {
        switch content.phase {
        case .welcome: WelcomeView(send: send)
        case .checking(let progress): CheckingView(progress: progress)
        case .home(let home):
            HomeView(home: home, chip: content.chip, notices: content.notices) { send(.allowAccess) }
        }
    }
}
