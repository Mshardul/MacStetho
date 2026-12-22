import MacStethoScreens
import MacStethoSettings
import Testing

@MainActor @Test func projectFoldersAreChangedByNameOnly() async {
    let saved = FakePreferences()
    let model = makeModel(choices: saved)
    await model.loadSaved()

    let guess = model.content().projectFolders
    #expect(guess.isGuess)
    #expect(guess.rows.map(\.name) == ["Developer", "Projects", "Code", "GitHub", "Sites"])
    #expect(guess.speech.body.hasSuffix("macOS may ask you first. Say no and I just skip that folder."))
    #expect(await saved.saved.projectFolders == nil)

    // Removing from the guess makes it the user's own list.
    model.send(.removeProjectFolder("Code"))
    await model.loadSaved()
    #expect(!model.content().projectFolders.isGuess)
    #expect(await saved.saved.projectFolders == ["Developer", "Projects", "Documents/GitHub", "Sites"])

    // Added trimmed and once; a full path or a step up is refused.
    for typed in ["  Work/apps ", "Work/apps", "", "../x", "/Users/example/x", "~/x", "a/../b"] {
        model.send(.addProjectFolder(typed))
        await model.loadSaved()
    }
    #expect(await saved.saved.projectFolders == ["Developer", "Projects", "Documents/GitHub", "Sites", "Work/apps"])
    #expect(model.content().projectFolders.rows.last?.name == "apps")

    // Removing every folder keeps an empty list, which is not the guess.
    for id in model.content().projectFolders.rows.map(\.id) {
        model.send(.removeProjectFolder(id))
        await model.loadSaved()
    }
    #expect(await saved.saved.projectFolders == [])
    #expect(model.content().projectFolders.rows.isEmpty)
    #expect(!model.content().projectFolders.isGuess)
    #expect(model.content().projectFolders.speech.headline == "Nowhere to look")
}
