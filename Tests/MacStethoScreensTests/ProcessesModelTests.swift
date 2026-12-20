import Foundation
import MacStethoCore
import MacStethoScreens
import Testing

@MainActor @Test func leavingThePageDropsTheList() async {
    let model = makeModel()
    await model.open()
    model.send(.select(.processes))
    await model.waitForProcesses()
    #expect(model.content().processes.state == .ready)
    #expect(model.content().title == "Processes: 3 running")

    model.send(.select(.scan))
    #expect(model.content().processes.state == .notRead)

    // A read still held when the user leaves must not bring the list back once it ends.
    let gate = Gate()
    let held = makeModel(inventory: FakeInventory(gate: gate))
    await held.open()
    held.send(.select(.processes))
    await gate.entered()
    #expect(held.content().processes.state == .reading)
    held.send(.select(.scan))
    await gate.open()
    await held.waitForProcesses()
    #expect(held.content().processes.state == .notRead)
}

@MainActor @Test func aListThatCannotBeReadSaysSoAndReadsAgain() async {
    let model = makeModel(inventory: FakeInventory(fails: .permissionDenied))
    await model.open()
    model.send(.select(.processes))
    await model.waitForProcesses()
    #expect(model.content().processes.state == .couldNotCheck(.permissionDenied))
    #expect(model.content().processes.subtitle == "Nothing was changed.")
}

@MainActor @Test func theViewAndSearchChangeButThePickStays() async {
    let model = makeModel()
    await model.open()
    model.send(.select(.processes))
    await model.waitForProcesses()
    let key = "412-1000"
    model.send(.processesPick(key))
    model.send(.processesView(.ports))
    #expect(model.content().processes.selected == key)
    #expect(model.content().processes.ports.map(\.port) == [3000])
    model.send(.processesView(.all))
    model.send(.processesSearch("ADOBE"))
    #expect(model.content().processes.rows.map(\.name) == ["Adobe Creative Cloud Helper"])
}

@MainActor @Test func showInProcessesPicksTheSameProcess() async {
    let model = makeModel()
    await model.open()
    model.send(.showInProcesses(name: "node", startedAt: nodeStart))
    await model.waitForProcesses()
    let page = model.content()
    #expect(page.page == .processes && page.processes.view == .all)
    #expect(page.processes.selected == "412-1000" && page.processes.detail?.title == "node")

    // Another process that has taken the name, or one that is gone, is not the pick.
    model.send(.select(.scan))
    model.send(.showInProcesses(name: "node", startedAt: Date(timeIntervalSince1970: 5)))
    await model.waitForProcesses()
    #expect(model.content().processes.detail == nil)
    #expect(model.content().processes.advice.title == "That one has stopped")
}

@MainActor @Test func showPortsOpensPorts() async {
    let model = makeModel()
    await model.open()
    model.send(.showPorts)
    await model.waitForProcesses()
    #expect(model.content().page == .processes && model.content().processes.view == .ports)
    #expect(model.content().processes.ports.first?.name == "node")
}

@MainActor @Test func processorAndMemoryPanelsLinkToProcesses() async {
    let processor = makeModel(extra: [processorCheck(), memoryCheck(server: true)])
    await processor.open()
    processor.send(.start)
    await processor.waitForCheck()
    processor.send(.pick("12"))
    #expect(
        processor.content().processor.detail?.links == [
            .showInProcesses(name: "Code Helper (Renderer)", startedAt: nil)
        ])
    processor.send(.select(.memory))
    processor.send(.pick("23"))
    #expect(
        processor.content().memory.detail?.links == [.showPorts, .showInProcesses(name: "node", startedAt: nil)])
}
