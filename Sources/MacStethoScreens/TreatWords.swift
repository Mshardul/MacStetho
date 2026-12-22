import Foundation
import MacStethoCore

/// The words of the Prescription steps, in the doctor's voice, as the approved mockup has them. None is built from
/// a path or a file's contents: an item is named by its name only, such as a project's folder name.
public enum TreatWords {
    /// The button that picks every Safe finding.
    public static let selectAllSafe = "Select all safe"
    /// The button under the total box that opens the consent dialog.
    public static let review = "Review and treat"
    /// The button on the treating screen.
    public static let stop = "Stop after this item"
    /// The button that shows the consent dialog again after a refusal or a partly done treatment.
    public static let tryAgain = "Try again"
    /// The button that sets an unreadable ignore list aside.
    public static let startNewList = "Start a new list"
    /// The button that closes a partly done result.
    public static let leaveIt = "Leave it"
    /// The button that closes a result that went well.
    public static let done = "Done"
    /// The button that opens the item by item list of a partly done result.
    public static let seeWhatHappened = "See what happened"
    /// The button of the "What happened" dialog.
    public static let close = "Close"
    /// The title of the dialog that lists what happened to each item.
    public static let detailsTitle = "What happened"

    /// The word between the free space now and after, as in "15 GB to 35.4 GB".
    public static let between = "to"

    /// The badge of a finding: how much removing it can cost.
    public static func riskName(_ risk: Risk) -> String {
        switch risk {
        case .safe: "Safe"
        case .careful: "Careful"
        case .risky: "Risky"
        }
    }

    static let pageTitle = "Prescription"
    static let pickingSubtitle = "Pick what to treat. Nothing happens until you agree."
    static let listSubtitle = "What the last checkup found."
    static let treatingTitle = "Treating"
    static let treatingSubtitle = "Please keep MacStetho open."
    static let doneTitle = "Treatment done"
    static let partlyTitle = "Treatment partly done"
    static let recorded = "Written to your record."
    static let notAllRecorded = "Not all of it is in your record."
    static let nothingChanged = "Nothing was changed."
    static let notNow = "Not now"
    static let keepThem = "Keep them"
    static let moveToTrash = "Move to Trash"
    static let deleteAndMove = "Delete and move to Trash"
    static let deleteText = "These are deleted for good. They rebuild or download again by themselves."
    static let foldersText =
        "I could not tell what made these folders. "
        + "If they hold something you made, it is gone once you empty the Trash."
    static let itemsText =
        "I am not sure these are only leftovers. They go to the Trash, so you can look before you empty it."
    static let rebuildsText = "The ones I delete rebuild or download again by themselves."
    static let treatedSubtitle = "Treated just now."
    /// The page once Done is pressed, as the mockup's "After treatment" view has it.
    static let afterTreatment = TreatAfter(
        title: "Run a checkup to see what is left",
        text: "What I showed you was from before the treatment, so I will not list it again.",
        button: "Run checkup", command: .start)
    static let riskyQuestion =
        "One of these is Risky: it may be gone for good, and I cannot bring it back. Are you sure?"
    static let riskyLabel = "Includes a Risky item. You will be asked about it separately."
    static let carefulLabel =
        "Includes a Careful item. It goes to the Trash. Free space after treatment, once the Trash is emptied"
    static let freeLabel = "Free space after treatment, once the Trash is emptied"
    static let stopping = "I will stop after this item. What is done stays done."
    static let youStopped = "You stopped the treatment. I left the rest as it was."
    static let recordStopped =
        "I stopped because I could not write to your record. I left the rest as it was."
    static let nothingNeeded = "Nothing needed removing."
    static let allGone = "Everything was already gone."
    static let getTheRest = "Empty the Trash yourself to get the rest."
    static let detailsRecorded = "Written to your record. Nothing outside this list was changed."
    static let detailsNotAll = "Not all of this is in your record. Nothing outside this list was changed."
    static let deleted = "Deleted"
    static let movedToTrash = "Moved to the Trash"
    static let notInRecord = ", not in your record"
    static let alreadyGone = "Already gone, nothing to do."
    static let notRemoved = "Not removed. Nothing in it was changed."
    static let notTouched = "Not touched"

    /// What the page says when a treatment was refused: a title and one sentence.
    static func refused(listUnreadable: Bool) -> (title: String, text: String) {
        listUnreadable
            ? ("I cannot treat anything right now", "I cannot read your ignore list, so I will not remove anything.")
            : ("I cannot write to your record", "I will not remove anything I cannot write down.")
    }

    /// "Delete 4 items, 20.4 GB?"
    static func deleteTitle(_ count: Int, _ bytes: Int64) -> String {
        "Delete \(counted(count, "item")), \(size(bytes))?"
    }

    /// "Delete 4 items"
    static func deleteButton(_ count: Int) -> String {
        "Delete \(counted(count, "item"))"
    }

    /// "Move 2 folders to the Trash?", or "Move 1 item to the Trash?" unless all are unmarked build folders.
    static func trashTitle(_ count: Int, folders: Bool) -> String {
        "Move \(counted(count, folders ? "folder" : "item")) to the Trash?"
    }

    /// What going to the Trash can cost: the build folders' words, or a neutral line for anything else.
    static func trashText(folders: Bool) -> String {
        folders ? foldersText : itemsText
    }

    /// "Delete 2 items and move 1 folder to the Trash?"
    static func mixedTitle(deleting: Int, trashing: Int, folders: Bool) -> String {
        "Delete \(counted(deleting, "item")) and move \(counted(trashing, folders ? "folder" : "item")) to the Trash?"
    }

    /// The deleted ones rebuild; then what the Trash can cost.
    static func mixedText(folders: Bool) -> String {
        folders
            ? "\(rebuildsText) I could not tell what made the folders. "
                + "If they hold something you made, it is gone once you empty the Trash."
            : "\(rebuildsText) I am not sure the others are only leftovers. "
                + "They go to the Trash, so you can look before you empty it."
    }

    /// "Clearing npm cache"
    static func clearing(_ name: String) -> String {
        "Clearing \(name)"
    }

    /// "2 of 4 items. Stopping keeps what is already done."
    static func progress(_ number: Int, of total: Int) -> String {
        "\(number) of \(counted(total, "item")). Stopping keeps what is already done."
    }

    /// "20.4 GB freed. 3.2 GB waits in the Trash." Space in the Trash is never called freed.
    static func money(freed: Int64, trashed: Int64) -> String? {
        let freedLine = freed > 0 ? "\(size(freed)) freed." : nil
        let trashLine = trashed > 0 ? "\(size(trashed)) waits in the Trash." : nil
        let said = [freedLine, trashLine].compactMap { $0 }
        return said.isEmpty ? nil : said.joined(separator: " ")
    }

    /// "Your disk should now have about 35.4 GB free." An estimate from the checkup's reading, so it says so.
    static func nowFree(_ bytes: Int64) -> String {
        "Your disk should now have about \(size(bytes)) free."
    }

    /// "2 of 4 items treated"
    static func treated(_ count: Int, of total: Int) -> String {
        "\(count) of \(counted(total, "item")) treated"
    }

    /// "npm cache could not be removed. Nothing in it was changed." At most two names; with more, a count
    /// ("5 items could not be removed"), so the page summary stays short. Every name is in "What happened".
    static func failed(_ names: [String]) -> String {
        let who = names.count > 2 ? counted(names.count, "item") : listed(names)
        return "\(who) could not be removed. Nothing in \(names.count == 1 ? "it" : "them") was changed."
    }

    /// "beta-app was removed, but it is not in your record."
    static func unrecorded(_ name: String) -> String {
        "\(name) was removed, but it is not in your record."
    }

    /// Disk space in GB of 1,000,000,000 bytes with one decimal, rounded down so it is never overstated. Under
    /// 100 MB it is said in MB.
    static func size(_ bytes: Int64) -> String {
        let bytes = max(bytes, 0)
        if bytes < 100_000_000 {
            let megabytes = bytes / 1_000_000
            return megabytes < 1 ? "Less than 1 MB" : "\(megabytes) MB"
        }
        let tenths = bytes / 100_000_000
        return "\(tenths / 10).\(tenths % 10) GB"
    }

    /// Free space in whole GB, rounded down, as "15 GB".
    static func wholeSize(_ bytes: Int64) -> String {
        "\(Format.gigabytes(Double(bytes), .down)) GB"
    }

    private static func counted(_ count: Int, _ noun: String) -> String {
        "\(count) \(noun)\(count == 1 ? "" : "s")"
    }

    private static func listed(_ names: [String]) -> String {
        guard let last = names.last else { return "" }
        return names.count == 1 ? last : "\(names.dropLast().joined(separator: ", ")) and \(last)"
    }
}
