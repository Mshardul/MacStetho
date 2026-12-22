import Foundation
import MacStethoCollector

/// What the user asked for.
public enum Command: Equatable, Sendable {
    case select(Page)
    case start, stop, showCheckList, hideCheckList, allowAccess
    case choose(String)
    /// Shows the panel for a process on the Processor or Memory page. `nil` closes it, but the window never
    /// sends it: picking the same row again keeps the panel, and leaving the page or a new checkup closes it.
    case pick(String?)
    case ignore(String)
    case stopIgnoring(String)
    case retryList, startNewList, showListFile, seeIgnored
    case recordTab(RecordTab)
    case settingsTab(SettingsTab)
    case setMoodFollows(Bool)
    /// Turns saving each checkup to the history on or off. What is already saved stays.
    case setKeepHistory(Bool)
    /// Asks "Clear history?" first. Nothing is deleted until `clearHistory`.
    case askToClearHistory, cancelClearHistory
    /// Deletes every saved checkup and set-aside history file.
    case clearHistory
    case copyReport, saveReport
    /// A switch of the first-run dialog, before Continue is pressed.
    case setOnboardingChoice(OnboardingSwitch, Bool)
    /// Applies the first-run switches, or applies none of them.
    case finishOnboarding, skipOnboarding
    /// Turns checking in the background on or off.
    case setMonitoring(Bool)
    /// Turns starting at login on or off.
    case setOpenAtLogin(Bool)
    /// Makes the menu bar icon grey, or coloured again.
    case setGreyIcon(Bool)
    /// Turns one kind of alert on or off.
    case setAlertType(Problem.Kind, Bool)
    /// Mutes one problem until tomorrow, takes that back right after, or ends it later in Settings.
    case muteToday(String)
    case undoMute(String)
    case unmute(String)
    /// The answers to the questions asked as the window closes and at the first serious problem.
    case answerLoginAtClose(Bool)
    case dismissCloseNotice
    case answerAlertsAsk(Bool)
    /// Opens the page of the problem a notification was about.
    case openProblem(String)
    /// What needs the Mac itself, so the app does it: open a pane of System Settings, or quit.
    case openLoginSettings, openNotificationSettings, quitApp
    /// Reads the process list again. The Processes page also reads when it is opened.
    case readProcesses
    /// Reads the startup list again. The Startup page also reads when it is opened.
    case readStartup
    /// Reads the Battery page's live lists again.
    case readBattery
    /// Picks an energy row, or closes the panel with `nil`.
    case batteryPick(String?)
    /// Reads the Network page's live rate, day list and connections again.
    case readNetwork
    /// Picks a network row, or closes the panel with `nil`.
    case networkPick(String?)
    /// Which battery graph is shown.
    case batteryGraph(BatteryGraph)
    /// Shows the panel for a startup item by its label, or closes it with `nil`.
    case startupPick(String?)
    /// Flips a startup item. Switching off from the list asks first, unless its panel was already shown.
    case startupFlip(id: String, isOn: Bool)
    /// Answers the question about switching off: yes, or keep it on.
    case confirmSwitchOff, cancelSwitchOff
    /// The list shown on the Processes page. The pick stays.
    case processesView(ProcessesView)
    /// What was typed in the Processes search box.
    case processesSearch(String)
    /// What the Processes lists are sorted by.
    case processesSort(ProcessesSort)
    /// Shows the panel for a process by its key, or closes it with `nil`.
    case processesPick(String?)
    /// Opens or closes a group of the By app list.
    case toggleProcessGroup(String)
    /// Opens Processes, in the All list, on one process by name and start time.
    case showInProcesses(name: String, startedAt: Date?)
    /// Opens Processes on its Ports list.
    case showPorts
    /// Prescription: pick or unpick a finding, pick every Safe one, preview, agree, and answer the Risky question.
    case togglePick(String)
    case selectAllSafe, review, cancelReview, confirmTreat
    case setSecondConfirmed(Bool)
    /// Prescription: stop after this item, close the result, try again, and open or close "What happened".
    case stopTreating, finishTreat, retryTreat, showTreatDetails, closeTreatDetails
    /// Settings > Folders: stops looking in a project folder, by its name from the home folder.
    case removeProjectFolder(String)
    /// Settings > Folders: starts looking in a folder, named from the home folder. A path or ".." is refused.
    case addProjectFolder(String)

    /// Whether the background model, not the window's model, handles this command.
    var isBackground: Bool {
        switch self {
        case .setOnboardingChoice, .finishOnboarding, .skipOnboarding, .setMonitoring, .setOpenAtLogin,
            .setAlertType, .muteToday, .undoMute, .unmute, .answerLoginAtClose, .dismissCloseNotice,
            .answerAlertsAsk, .openProblem, .setGreyIcon:
            true
        default:
            false
        }
    }
}
