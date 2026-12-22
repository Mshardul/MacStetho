/// One line of a list on the Prescription page: a name and what goes with it, such as a size or what happened.
public struct TreatLine: Equatable, Sendable {
    /// An item or finding by its name, never a path.
    public let name: String
    /// Its size, or what happened to it.
    public let value: String

    /// One line.
    public init(name: String, value: String) {
        self.name = name
        self.value = value
    }
}

/// The figures of the total box while picking.
public struct TreatTotal: Equatable, Sendable {
    /// What the figure means, and what the picked items include.
    public let label: String
    /// Whether the label is a warning, because a Risky item is picked.
    public let warns: Bool
    /// The free space now, if the disk was read.
    public let freeNow: String?
    /// The free space after treatment once the Trash is emptied, or nil when nothing is picked.
    public let freeAfter: String?
    /// The space the picked findings hold.
    public let picked: String
    /// Whether "Review and treat" can be pressed.
    public let canReview: Bool

    /// The total box.
    public init(label: String, warns: Bool, freeNow: String?, freeAfter: String?, picked: String, canReview: Bool) {
        self.label = label
        self.warns = warns
        self.freeNow = freeNow
        self.freeAfter = freeAfter
        self.picked = picked
        self.canReview = canReview
    }
}

/// What the page shows once Done is pressed: no list, because what was listed is from before the treatment.
public struct TreatAfter: Equatable, Sendable {
    /// The title, "Run a checkup to see what is left".
    public let title: String
    /// Why nothing is listed.
    public let text: String
    /// The button's label, "Run checkup".
    public let button: String
    /// What the button sends: a new checkup.
    public let command: Command

    /// The page after a treatment.
    public init(title: String, text: String, button: String, command: Command) {
        self.title = title
        self.text = text
        self.button = button
        self.command = command
    }
}

/// The consent dialog: what goes, how, and the buttons.
public struct TreatConfirm: Equatable, Sendable {
    /// The question, such as "Delete 4 items, 20.4 GB?".
    public let title: String
    /// What happens to them and what can be lost.
    public let text: String
    /// What goes, by name and size.
    public let lines: [TreatLine]
    /// The main button, such as "Delete 4 items".
    public let confirm: String
    /// The button that closes the dialog and changes nothing.
    public let cancel: String
    /// The doctor's face.
    public let mood: Mood
    /// The second question asked when a Risky item is picked, or nil.
    public let second: String?
    /// Whether the second question was answered yes.
    public let secondConfirmed: Bool

    /// The dialog.
    public init(
        title: String, text: String, lines: [TreatLine], confirm: String, cancel: String, mood: Mood,
        second: String? = nil, secondConfirmed: Bool = false
    ) {
        self.title = title
        self.text = text
        self.lines = lines
        self.confirm = confirm
        self.cancel = cancel
        self.mood = mood
        self.second = second
        self.secondConfirmed = secondConfirmed
    }

    /// Whether the main button can be pressed: always, unless a Risky item waits for its second answer.
    public var canConfirm: Bool { second == nil || secondConfirmed }
}

/// The treating screen.
public struct TreatProgressWords: Equatable, Sendable {
    /// What is being removed now, such as "Clearing npm cache".
    public let title: String
    /// How far it has got.
    public let text: String
    /// How far it has got, from 0 to 1.
    public let fraction: Double
    /// Whether "Stop after this item" was pressed.
    public let stopping: Bool

    /// The treating screen.
    public init(title: String, text: String, fraction: Double, stopping: Bool) {
        self.title = title
        self.text = text
        self.fraction = fraction
        self.stopping = stopping
    }
}

/// What a treatment did, done or partly done. Space in the Trash is never called freed.
public struct TreatDone: Equatable, Sendable {
    /// Whether something failed, was stopped or could not be written to the record.
    public let isPartial: Bool
    /// The short line, such as "20.4 GB freed. 3.2 GB waits in the Trash." or "2 of 4 items treated".
    public let headline: String
    /// The rest of what the doctor says.
    public let text: String
    /// The doctor's face.
    public let mood: Mood
    /// Whether everything that happened was written to the record.
    public let recorded: Bool
    /// Whether some items are left that "Try again" would treat.
    public let canRetry: Bool
    /// What happened to each item, shown only in the "What happened" dialog.
    public let details: [TreatLine]
    /// The line above the list in the "What happened" dialog.
    public let detailsText: String

    /// The result.
    public init(
        isPartial: Bool, headline: String, text: String, mood: Mood, recorded: Bool, canRetry: Bool,
        details: [TreatLine], detailsText: String
    ) {
        self.isPartial = isPartial
        self.headline = headline
        self.text = text
        self.mood = mood
        self.recorded = recorded
        self.canRetry = canRetry
        self.details = details
        self.detailsText = detailsText
    }
}
