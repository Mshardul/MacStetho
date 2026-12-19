# Conventions

What anyone working on MacStetho keeps in mind: developers, designers and agents. It holds only what no tool checks. Formatting, size limits and the module rules are enforced by `.swift-format`, `.swiftlint.yml`, the commit hooks and CI, and are not repeated here.

What the app does is in the [design doc](docs/superpowers/specs/2026-12-13-macstetho-design.md). Where a later spec narrows it or a mockup, the later spec wins.

## Truth and safety

- Never say something was checked, or is healthy, unless a check ran and showed it.
- "Could not check", "switched off", "ignored" and "not built yet" are different things and are said differently.
- Never present a guess as a fact.
- Nothing is deleted, quit or paused without a click. Nothing is deleted that the user was not told about.
- A file of the user's that cannot be read is set aside or left alone, never overwritten.
- When a safety list cannot be read, the app shows more and does less.

## Privacy

- The shareable report takes its words from the code and its values as numbers. Text read from the Mac gets in only where the design names it.
- Messages shown to the user never hold a path or the contents of a file.
- Why something failed is kept as one of a fixed set of reasons, not as error text.
- Use made-up data in tests, mockups, docs and examples.

## Words on screen

- The doctor speaks as "I", in short plain sentences.
- The medical theme names places (Checkup, Prescription, Medical record). Risk levels, delete buttons and warnings stay in plain language.
- Buttons and titles use sentence case. A button says what it does.
- A warning says what can happen. A failure says whether anything was changed.
- Free space rounds down, so it is never overstated. Disk sizes count 1 GB as 1,000,000,000 bytes, memory as 1,073,741,824.

## Screens

- Colours, spacing and corner sizes come from `Theme`, whose values are those of the mockups' `tokens.css`.
- Every page is in the side rail from the start. An unbuilt page or tab says "Not built yet".
- An empty page has the doctor, a title and one sentence, with a button only if there is something to do.
- Actions sit at the bottom right of the box they belong to (doctor bubble, dialog, speech box), with the main action rightmost and the others to its left.
- Actions never scroll with the text. In the doctor bubble the words scroll and the actions stay in a fixed bar below them, set off by a thin line.
- Gap between text and actions is `--space-4`. Gap between buttons is `--space-3`.
- Buttons inside the light doctor bubble use dark colours (`.bubble .btn-*`), so they stay visible.
- A settings row has a short title and a one-line note, because rows have a fixed height. Longer explanations go in the doctor's bubble beside it.
- A message never pushes other content aside. It sits at the bottom left.
- A custom control tells VoiceOver its name and whether it is selected or off.
- Content that may scroll uses `Scrolling`, so it can still be drawn in a test.
- The app must stay light on an 8 GB Mac. The limits are in the design doc.

## Mockups

- A screen is settled in mockups before it is built.
- The HTML holds no styling. All of it comes from the shared CSS.
- Screens are built from the shared parts in `js/components/`, with data from `js/data.js`.
- A mockup shows the unhappy states too: empty, could not check, and failed.

## Code

- Each check is its own module: it collects facts, judges them, explains them and, later, acts.
- A check reads the Mac through a protocol, so it can be given made-up facts.
- `MacStethoScreens` decides what is shown and in which words. `MacStethoUI` draws plain values and sends commands. Only the app target and `MacStethoSystem` touch the real Mac.
- Everything the app can do works without the interface, so a command-line version can be added.
- One broken check or setting does not stop the others.

## Tests

- Add a test when it protects something a person would notice in the app: a behaviour, a privacy or safety rule, or how a screen state looks.
- Do not add a test for every small issue, ticket or fix.
- Prefer one test through the model over several on its parts.

## Docs and history

- Specs go in `docs/superpowers/specs/`, with the same front matter as the ones there. Implementation plans are scratch and go in `.superpowers/plans/`.
- When a new spec replaces part of an old one, say so at the old line.
- Commit messages start with `feat:`, `fix:`, `docs:` or `chore:`.
