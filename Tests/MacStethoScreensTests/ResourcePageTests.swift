import Foundation
import MacStethoCore
import MacStethoScreens
import MacStethoSettings
import Testing

@MainActor
private func page(
    _ check: FakeResource, picked: String? = nil, off: Bool = false, memory: Bool = false
) async -> ResourcePageContent {
    let settings = AppSettings(disabledChecks: off ? [check.id] : [])
    let model = makeModel(loaded: LoadedSettings(settings: settings, problems: []), extra: [check])
    await model.open()
    model.send(.start)
    await model.waitForCheck()
    model.send(.pick(picked))
    return memory ? model.content().memory : model.content().processor
}

/// Every word on the page, so a missing or extra button can be looked for.
private func words(_ content: ResourcePageContent) -> String {
    var all = [content.title, content.subtitle, content.advice.title, content.advice.text]
    all += content.graph.yLabels + [content.graph.title, content.graph.emptyMessage ?? ""]
    all += content.rows.flatMap { [$0.name, $0.note, $0.value] }
    if let detail = content.detail {
        all += [detail.title, detail.tag ?? "", detail.why, detail.note]
        all += detail.facts.flatMap { [$0.label, $0.value] }
    }
    return all.joined(separator: "\n").lowercased()
}

private enum Scenario: CaseIterable, Sendable, CustomTestStringConvertible {
    case notChecked, checking, switchedOff, refused, failed, calm, stuck, appPicked, systemPicked, leftoverPicked

    var testDescription: String { String(describing: self) }

    @MainActor
    func content() async -> ResourcePageContent {
        switch self {
        case .notChecked: return makeModel().content().processor
        case .checking: return await whileChecking()
        case .switchedOff: return await page(processorCheck(), off: true)
        case .refused: return await page(failing(ReadError.permissionDenied))
        case .failed: return await page(failing(StoreError()))
        default: return await listed()
        }
    }

    @MainActor
    private func listed() async -> ResourcePageContent {
        switch self {
        case .stuck: await page(processorCheck(stuck: true))
        case .appPicked: await page(processorCheck(), picked: "12")
        case .systemPicked: await page(processorCheck(), picked: "13")
        case .leftoverPicked: await page(processorCheck(leftover: true), picked: "14")
        default: await page(processorCheck())
        }
    }

    private func failing(_ error: any Error) -> FakeResource {
        FakeResource(id: "processor", area: .processor, failure: error)
    }

    @MainActor
    private func whileChecking() async -> ResourcePageContent {
        let gate = Gate()
        let model = makeModel(gate: gate)
        model.send(.start)
        await gate.entered()
        let shown = model.content().processor
        model.send(.stop)
        await gate.open()
        await model.waitForCheck()
        return shown
    }

    struct Expected {
        var state: ResourcePageContent.State
        var title: String
        var rows: [String] = []
    }

    var expected: Expected {
        let calmRows = ["Dropbox", "Code Helper (Renderer)", "WindowServer"]
        let stuck = "Processor: one thing stuck"
        switch self {
        case .notChecked: return Expected(state: .notChecked, title: "Processor")
        case .checking: return Expected(state: .checking, title: "Processor")
        case .switchedOff: return Expected(state: .switchedOff, title: "Processor")
        case .refused, .failed:
            let reason = self == .refused ? CouldNotCheckReason.permissionDenied : .failed
            return Expected(state: .couldNotCheck(reason), title: "Processor: could not check")
        case .calm, .appPicked, .systemPicked:
            return Expected(state: .ready(calm: true), title: "Processor: calm at 23%", rows: calmRows)
        case .stuck:
            return Expected(
                state: .ready(calm: false), title: stuck, rows: ["Google Chrome Helper (Renderer)"] + calmRows)
        case .leftoverPicked:
            return Expected(
                state: .ready(calm: false), title: "Processor: one thing left behind",
                rows: ["Adobe Creative Cloud Helper"] + calmRows)
        }
    }
}

@MainActor @Test(arguments: Scenario.allCases)
private func resourcePageStates(scenario: Scenario) async {
    let content = await scenario.content()
    let expected = scenario.expected
    #expect(content.state == expected.state)
    #expect(content.title == expected.title)
    #expect(content.rows.map(\.name) == expected.rows)
    // The pages are read only: nothing on them offers to stop, pause or reveal anything.
    let text = words(content)
    #expect(!["quit", "pause", "reveal"].contains { text.contains($0) })
}

@MainActor @Test func theWordsMatchTheApprovedPages() async {
    #expect(
        await Scenario.refused.content().advice.text == "macOS did not let me read the list of running apps.")
    #expect(await Scenario.refused.content().subtitle == "Nothing was changed.")
    #expect(await Scenario.failed.content().advice.text == "I could not read the list of running apps. Try again.")
    #expect(await Scenario.calm.content().advice.title == "All quiet")

    let stuck = await Scenario.stuck.content()
    #expect(stuck.rows.first?.tone == .warning)
    #expect(stuck.rows.first?.note == "Google Chrome")
    #expect(stuck.rows.first?.value == "97%")
    #expect(stuck.advice.title == "One thing is stuck")
    #expect(stuck.detail == nil)

    let app = await Scenario.appPicked.content().detail
    #expect(app?.isSystem == false)
    #expect(app?.tag == nil)
    #expect(app?.facts.first == .init(label: "Belongs to", value: "Visual Studio Code"))

    let system = await Scenario.systemPicked.content().detail
    #expect(system?.isSystem == true)
    #expect(system?.tag == "Part of macOS")

    let left = await Scenario.leftoverPicked.content()
    #expect(left.rows.first?.note == "Adobe Creative Cloud is closed")
    #expect(left.detail?.tag == "Left behind")
    #expect(left.advice.title == "One thing was left behind")
    #expect(!left.advice.text.contains("stuck"))
    #expect(left.detail?.facts.first == .init(label: "Belongs to", value: "Adobe Creative Cloud, closed"))
}

@MainActor @Test func anIgnoredFindingIsDrawnAsIgnoredNotHidden() async {
    let check = processorCheck(stuck: true)
    let id = "processor.stuck.Google Chrome Helper (Renderer)"
    let model = makeModel(extra: [check])
    await model.open()
    model.send(.start)
    await model.waitForCheck()
    model.send(.ignore(id))
    await model.waitForList()
    let content = model.content().processor
    #expect(content.rows.first { $0.isIgnored }?.name == "Google Chrome Helper (Renderer)")
    #expect(content.rows.first { $0.isIgnored }?.tone == .normal)
    #expect(content.state == .ready(calm: true))
    #expect(content.advice.title == "Warning ignored")
}

@MainActor @Test func choosingAnotherPageClosesThePanel() async {
    let model = makeModel(extra: [processorCheck()])
    await model.open()
    model.send(.start)
    await model.waitForCheck()
    model.send(.pick("12"))
    #expect(model.content().processor.detail?.title == "Code Helper (Renderer)")
    model.send(.select(.memory))
    #expect(model.content().processor.detail == nil)
}

@MainActor @Test func aNewCheckupClosesThePanelAndRefusedAccessOffersNone() async {
    let model = makeModel(extra: [processorCheck()])
    await model.open()
    model.send(.start)
    await model.waitForCheck()
    model.send(.pick("12"))
    model.send(.start)
    await model.waitForCheck()
    #expect(model.content().processor.detail == nil)

    let refused = FakeResource(id: "processor", area: .processor, failure: ReadError.permissionDenied)
    let other = makeModel(extra: [refused])
    await other.open()
    other.send(.start)
    await other.waitForCheck()
    guard case .home(let home) = other.content().phase else {
        Issue.record("no home")
        return
    }
    #expect(!home.parts[0].offersAccess)
    #expect(home.parts[0].state == .couldNotCheck)
}

@MainActor @Test func treatSaysWhenNothingWasChecked() async {
    let model = makeModel(disk: FakeDisk(fails: true))
    await model.open()
    model.send(.start)
    await model.waitForCheck()
    #expect(model.content().treat.speech.body.hasPrefix("I checked nothing."))
}

@MainActor @Test func theFaceFollowsTheChoiceAndTreatNamesWhatItChecked() async {
    for (follows, mood) in [(true, Mood.worried), (false, .content)] {
        let choices = FakePreferences(Preferences(moodFollowsMac: follows))
        let model = makeModel(choices: choices, extra: [processorCheck(stuck: true)])
        await model.open()
        model.send(.start)
        await model.waitForCheck()
        #expect(model.content().processor.mood == mood)
    }

    let failing = FakeResource(id: "processor", area: .processor, failure: ReadError.unavailable)
    let broken = makeModel(extra: [failing])
    await broken.open()
    broken.send(.start)
    await broken.waitForCheck()
    #expect(broken.content().treat.emptyWords?.title == "I could not check your processor")

    let fine = makeModel(extra: [processorCheck(), memoryCheck()])
    await fine.open()
    fine.send(.start)
    await fine.waitForCheck()
    let text = fine.content().treat.emptyWords?.text ?? ""
    #expect(text.hasPrefix("I checked your ") && text.hasSuffix(", and found nothing to treat."))
    #expect(text.contains("processor") && text.contains("memory") && text.contains("disk"))
}

@MainActor @Test func aRowNeverClaimsItStayedQuietWithoutKnowing() async {
    let calm = await Scenario.appPicked.content().detail
    #expect(calm?.note == "It is at 6% now.")
    #expect(!words(await Scenario.appPicked.content()).contains("did not stay high"))
}

@MainActor @Test func memoryPageNeverSaysIdleOrGrowing() async {
    let calm = await page(memoryCheck(), memory: true)
    #expect(calm.title == "Memory: 6.3 of 8 GB used")
    #expect(calm.rows.map(\.value) == ["1.8 GB", "1.2 GB"])

    let swapping = await page(memoryCheck(server: true, swap: true), memory: true)
    #expect(swapping.title == "Memory: swapping heavily")
    #expect(swapping.subtitle == "6.3 of 8 GB used, 3.1 GB moved to disk.")
    #expect(swapping.rows.map(\.name) == ["Google Chrome Helper (Renderer)", "kernel_task", "node"])
    #expect(swapping.rows.last?.note == "running for 3 days, port 3000")

    let picked = await page(memoryCheck(server: true, swap: true), picked: "23", memory: true)
    let text = words(picked) + words(swapping)
    #expect(!text.contains("idle"))
    #expect(!text.contains("grow"))
    #expect(!["quit", "pause", "reveal"].contains { text.contains($0) })
    #expect(picked.detail?.why == "It is running for 3 days, holding 1.1 GB, port 3000.")
    #expect(picked.detail?.note == "Nothing here shows whether anything uses it.")
    #expect(picked.detail?.tag == "Dev server")
    #expect(swapping.advice.text.contains("Nothing here shows whether anything uses it."))
}
