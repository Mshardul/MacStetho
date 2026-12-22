---
role: spec
created: 2026-12-22
last_updated: 2026-12-22
status: approved
---

# Developer leftovers and the treatment flow

The first slice of [Group C: Disk and apps](2026-12-14-feature-list.md). It is the first cleanup in the app, so it builds the treatment flow the other cleanups will use, and the first real check that can free space: developer caches and project build folders.

## Intent

Developer tools fill a disk quietly: Xcode's derived data, package caches, `node_modules` and `.build` folders in old projects. All of it rebuilds, but the user rarely knows how much there is or whether it is safe to remove. The doctor lists it, says what each item is and what removing it costs, and removes only what the user chose, after a preview.

The slice also unblocks the rest of the app. About fourteen items in Groups A and B wait on a first cleanup: preview, confirmation by risk level, Trash or delete, the activity log, and the guard against an unreadable ignore list.

## Goals

- A **Developer leftovers** check that finds two kinds of item:
  - **Caches** at fixed places: Xcode, npm, pnpm and other package or tool caches that rebuild themselves.
  - **Build folders** inside the user's projects, recognised by name plus a project marker beside them.
- A shared **Treatment** module that owns the safety rules, so later cleanups reuse it unchanged:
  - a risk level per item (Safe, Careful, Risky),
  - a preview of exactly what will go, with the total,
  - confirmation by risk level,
  - Trash or outright delete,
  - the ignore-list guard,
  - the activity log.
- A Treat page that lists the items, lets the user choose them one at a time or all Safe ones at once, previews, confirms, removes, and says what happened.
- An **activity log** the user can read on the page, with space freed.
- A **project folders** list in Settings: a starting guess list the user can change.
- Made-up data only. Real readers and deleters are compiled and never run by the author.

## Non-goals

- Restore from Trash and cleanup history. The log records enough to support it later.
- Quit and force quit.
- Local AI models, "projects untouched for months", Docker (Group D) and Xcode simulators or device support (not in the Must list).
- The file scanner and anything that needs it: the disk map, large files, add-a-folder to the ignore list. The project finder is behind a protocol so the scanner can replace the guess list.
- The administrator rights setting. Items that need it show instructions.
- A scheduled or unattended cleanup. Nothing is removed without a click.
- Searching the whole home folder (the design doc keeps that for later).

## Anti-goals

- Marking anything Safe that the app does not recognise.
- Removing anything the user was not shown in the preview.
- Showing a path, or the contents of a file, in any message, the activity log's on-screen words, or the shareable report. A project is shown by its folder name only.
- Overwriting a log or ignore list that cannot be read.
- Saying a cleanup freed space that the Mac did not free.
- Reading the user's real folders while building.

## Constraints

- [CONVENTIONS.md](../../../CONVENTIONS.md) applies. The check reads and removes through protocols so it can be given made-up facts. Words stay in `MacStethoScreens`. Only `MacStethoSystem` and the app target touch the real Mac.
- "If the protected or ignored list cannot be read, cleanup does not run." When the ignore list is unreadable, the page shows the items and a plain reason, and the remove button is off.
- Unrecognised is never Safe. Bulk choice never includes Risky.
- The user's own files go to the Trash. Caches that rebuild themselves are deleted outright after confirmation.
- The activity log holds file names, so it is encrypted, with the same sealing approach as the history ([EncryptedHistoryFile](../../../Sources/MacStethoHistory/EncryptedHistoryFile.swift)). An unreadable log is set aside, never overwritten. If the log cannot be written, the app does not remove anything, because nothing may be deleted without a record.
- The app stays under the memory limits in the design doc. The finder is shallow and bounded, and skips while the Mac is asleep.
- Mockups are settled before screens are built. The HTML holds no styling and uses the shared CSS.

## Approaches

Decided with the author, one question at a time.

1. **Which check first.** Developer leftovers. Chosen over Disk map and files (the bigger unblocker, but it needs the scanner and the flow together) and over Network (the last Group B Must).
2. **Size of the slice.** Fixed-location caches, project build folders found in the project folders, and the full flow. Chosen over caches only (a smaller proof, but no project finding) and over everything on the Must list including local AI models.
3. **Finding projects.** A guess list searched shallowly, shown and editable in Settings, behind a protocol so the scanner can replace it. Chosen over asking the user to add every folder, and over skipping build folders until the scanner exists. The author's goal is that the user never has to say where projects live once the scanner exists.
4. **Where the safety rules live.** A shared Treatment module fed by the check, built and tested first on made-up items, then the check on top. Chosen over doing everything inside the Developer leftovers check, which would put the rules where the next cleanup cannot reuse them.

## The design

### Risk and recognition

- **Safe:** rebuilds by itself. Caches at fixed places, and build folders where name and marker agree: `node_modules` beside `package.json`, `.build` beside `Package.swift`, `target` beside `Cargo.toml`, and the equivalent pairs for other common tools. Deleted outright after one confirmation.
- **Careful:** recoverable but costs time. A folder named `build` or `dist` with no marker beside it. It goes to the Trash, and the confirmation says what is lost.
- **Risky:** may be gone for good. Nothing in this slice, but the path exists and is tested: chosen one by one, with a second confirmation.

The existing `Risk` (`safe`, `careful`, `risky`) and `Action` in `MacStethoCore` carry this. `Risk` is separate from `Finding.Level`, which says how serious a problem is, not how safe something is to remove. Each finding carries one `Action` whose `risk` is the worst risk of the items inside it.

### What the user chooses

The unit the user picks on the Prescription page is a **finding**, as in the existing mockup ([treat.html](../../design/mockups/treat.html)). Findings of this check:

- one per cache kind (Xcode build data, npm cache, pnpm store, and so on), each Safe;
- **Build folders** whose name and marker agree: one finding, Safe;
- **Other build folders** with no marker: one finding, Careful, to the Trash.

The detail panel lists the items inside a finding by name and size (a project by its folder name only). Choosing single projects is not part of this slice. The mockup already holds the picking, consent, treating, done and partly-failed screens; this slice changes them only where listed under "Mockup changes".

### Mockup changes

- Remove "Undo what is in Trash", because restore waits for a later slice.
- Add the unhappy states the mockup lacks: cleanup off because the ignore list cannot be read, cleanup off because the record cannot be written.
- Add the project folders list to the Settings mockup.
- Keep "Stop after this item": the treating screen already shows it.
- The partly-failed screen holds only a short summary and its actions ("Quit Xcode and retry", "Leave it", "See what happened"). The item by item list is never on the page, because it can be long and must not overflow. "See what happened" opens it in a dialog whose list scrolls and whose Close button stays put. Decided with the author on review of the mockups.

### The pieces

- **Developer leftovers check** in its own module. It reads through a protocol for caches and a protocol for projects, judges items into a finding with its list of items, and explains each in plain words. It returns "could not check" when it cannot read.
- **Project finder protocol.** The first source is a guess list of common project folders, searched to a fixed shallow depth and skipping a folder that does not exist. When the scanner is built it supplies the projects, and the Settings list becomes extra folders only.
- **Treatment module.** Takes the items the user chose and:
  1. refuses if the ignore list cannot be read or the log cannot be written;
  2. drops anything on the ignore list;
  3. builds the preview (names, sizes, risk, total, and what each risk level will do);
  4. asks the right confirmation;
  5. removes each item by Trash or delete, one at a time, so one failure stops nothing else;
  6. writes the log;
  7. returns what was freed and what failed.
- **Activity log.** An encrypted file in the app's folder beside the history. Each entry has the time, the kind of item, its folder or cache name, how it was removed, its size, and whether it worked. Reading it shows the space freed over time.
- **Treat page.** The existing Prescription page: findings with size and risk badge, "Select all safe", a total box, a consent dialog that previews what goes, a treating screen with "Stop after this item", and done and partly-failed screens. Actions sit bottom right with the main action rightmost.
- **Settings.** A project folders list: the guess list, each entry removable, and a way to add one. It has its own short title and one-line note.

### Unhappy states (all in the mockups)

- Nothing found.
- Could not check (permission, or a folder cannot be read).
- Ignore list unreadable: cleanup off, with the reason.
- Log unreadable or not writable: cleanup off, with the reason.
- A removal fails for one item: the others go on, and the result says which failed and that nothing else was changed.
- An item was already gone when its turn came.
- Everything found is ignored.

## Left to the builder

- Exact cache locations and the list of marker pairs. Anything not in the list is not Safe.
- Search depth and the exact guess list, within "shallow, bounded, existing folders only".
- The wording of each explanation and confirmation, in the doctor's voice.
- The log's retention (sensible bound, like the history's).
- The moment the sizes are measured, and how long a measure may take before the page says "still measuring".
- Which tests protect the safety rules at the app level.

## Feature list changes when built

- Developer leftovers: Xcode, npm, pnpm and other caches; project build folders — built.
- Preview; confirmation by risk level; Trash or delete — built.
- Bulk choice without Risky; unrecognised never Safe — built.
- Activity log — built, with encryption.
- No cleanup if the ignore list cannot be read — built.
- Restore from Trash and cleanup history — still waits, now only on its own slice.
- Quit and force quit — still waits on this flow, and is next.
- Folders the user adds — partly: the project folders list exists, the scanner's folders do not.
