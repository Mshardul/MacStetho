---
role: spec
created: 2026-12-20
last_updated: 2026-12-20
status: approved
---

# Startup: what starts on its own, and switching it off

A slice of [Group B: Live health](2026-12-14-feature-list.md). It adds the Startup page: what starts with the Mac or the login, which app it belongs to, and a switch to turn it off where macOS lets an app do that.

## Intent

A Mac slows down at login and drains memory in the background because of things the user never opened: updaters, helpers of apps long gone, sync tools. The user cannot easily see them. System Settings shows only some, with no sign of what they cost. This page lists them, says whose they are and what they hold, and lets the user switch one off after reading what is lost.

## Goals

- A **Startup** page (already in the side rail, now built) listing the launch agents and daemons found in the three launch folders, each with its name, owning app, whether it is switched on, and memory held now.
- A detail panel for the picked item: what it belongs to, where it comes from (user, all users, or system), memory now, and what switching it off loses.
- **Switch off and on** for the user's own launch agents, with the confirmation rule of the [design doc](2026-12-13-macstetho-design.md), section 5: a confirmation only when flipped from the list before the panel was seen; from the panel it acts at once; switching on never asks.
- **Instructions** instead of a switch for everything the app may not change: items for all users and system items. They say where in System Settings to go.
- Honest limits on screen: login items added in System Settings by other apps are not listed, and the page says so.
- Made-up data only. The real readers are written and compiled, never run by the author.

## Non-goals

- The **alert for a new startup item** (Good). It needs a saved "seen before" list and is built later; its row in the feature list stays blocked on this page and is marked ready when this ships.
- Switching off other apps' login items from System Settings. macOS offers no public way. An undocumented method was considered and rejected (see Approaches).
- Administrator rights. Items that need them show instructions, as the design doc says until that setting is built.
- Stopping an item that is running now. Switching off stops it starting again; it keeps running until the next restart or until its app is quit.
- Per-item explanations of what an item does. Only the facts are shown.
- Security judgement ("suspicious startup items" is Security health, a Good item of its own).
- Saving the list, findings, history, alerts or anything in the shareable report.

## Anti-goals

- Guessing why an item exists or whether it is needed. An item gets its facts and the line "I do not know this one." Never a guess shown as a fact.
- Saying an app "was removed" when only its program is missing. The page says "its program is not on this Mac".
- Reading or showing a path, an argument, an environment value or a file's contents. Only the item's label, its executable's name and the owning app's name are read.
- Running a command built from text read off the Mac. The switch uses only a label the current list holds.
- A switch that looks like it worked when it did not. The state shown is re-read after each change.

## Constraints

- [CONVENTIONS.md](../../../CONVENTIONS.md) applies: reader protocols in `MacStethoCore`, real readers in `MacStethoSystem`, words in `MacStethoScreens`, drawing in `MacStethoUI`, the page in the rail from the start, mockups settled first with unhappy states, no path in any message.
- Real data is off limits while building (CLAUDE.md). Real behaviour is checked from a shareable report the user sends.
- The app stays under 100 MB in the background and 200 MB with the window open. The page reads on open and on "Read again". It does not poll and keeps nothing after it is left.
- No administrator rights are asked for.

## Approaches

1. **A page of its own, with its own readers (chosen by the user).** Same pattern as [Processes](2026-12-19-processes-design.md): a reader protocol, a keeper that holds one reading while the page is open, plain values for the screen. Startup names never enter a check result, history or the report.
2. **A check inside the full checkup.** Gives findings with levels, but the design doc asks only for a list, a switch and an alert, and it would put names into results that history and the report read. Rejected.
3. **A fourth view on the Processes page.** Least code, but "what starts" is not "what runs": switched-off items and items not running would not fit, and the design doc gives Startup its own page. Rejected.

How far "switch off" goes (chosen by the user): **real switch-off for the user's own agents; instructions for the rest.** Rejected: a read-only page, and an undocumented method for other apps' login items, which may break after a macOS update.

## Design

### Readers

Two protocols in `MacStethoCore`, separate from the checkup readers:

| Reader | Does |
|---|---|
| `StartupReading` | `func items() async throws -> StartupSnapshot` |
| `StartupSwitching` | `func setOn(_ isOn: Bool, itemID: String) async throws` |

Both throw `ReadError` with a fixed reason, like the others.

`StartupSnapshot` holds `items: [StartupItem]`, `unreadable: Int` (files that could not be read, a count only) and `takenAt: Date`.

`StartupItem`:

| Field | Meaning |
|---|---|
| `id` | the item's label, as the launch file gives it. It is the only thing ever passed to the switch. |
| `name` | what the list shows: the executable's name, else the label |
| `owner` | `OwnerApp`: the app whose bundle holds the executable, `.none` when it is not inside an app, `.unknown` when that could not be told |
| `source` | `.user`, `.allUsers` or `.system`, by which folder it was found in |
| `isOn` | whether it will start next time. It is `false` when disabled |
| `programExists` | whether the executable it names is on this Mac, or `nil` when that could not be told |
| `executableName` | for matching against running processes; never shown as a path |

The real reader lives in `MacStethoSystem`:

- It lists `~/Library/LaunchAgents` (`.user`), `/Library/LaunchAgents` (`.allUsers`) and `/Library/LaunchDaemons` (`.system`).
- It keeps an item only if the file says it starts by itself: it runs at load or is kept alive.
- It reads the disabled state from `launchctl print-disabled` for the user's domain.
- A file that cannot be read, or has no label, is counted in `unreadable` and shown nowhere else.
- It keeps the label, executable name and owner. Arguments, paths, environment and every other key are dropped when the file is read.

`StartupSwitching`'s real implementation runs `launchctl disable` or `launchctl enable` for the user's domain, with the label as one separate argument and never through a shell. It only accepts an item that is in the last reading and has `source == .user`. It does not stop a running process. After the call the model reads the list again and shows what that says.

### Memory per item

The page reads the running processes once, through the existing `ProcessInventory`, and matches an item by its executable name. A match gives memory now; an item with no match shows "not running". More than one match sums them. A failed process read shows "not shown" for every item and does not stop the list. The subtitle sums what was read and says "at least" when any was not shown.

### Page states

| State | What it shows |
|---|---|
| Not read yet | the doctor, a title, one sentence, a "Read the list" button |
| Reading | the usual progress |
| Ready | the list, a toggle per row, and the doctor's summary |
| Nothing found | the doctor and "I found nothing that starts on its own in the folders I look in." The login items note still shows. |
| Part of the list is hidden | note at the bottom left: "N files I could not read." and, always: "Login items added in System Settings by other apps are not shown here." |
| Could not check | one reason from the fixed set, "nothing was changed", and a retry |
| Switch failed | the row keeps its real state, a message at the bottom left: "I could not switch it off. Nothing was changed." (or "on") |
| Switched off | the panel says it still runs until restart or quit, and that flipping the switch undoes it |

The page reads when opened and on "Read again", and is dropped when left, as Processes is.

### Rows and panel

- A row: name, a note ("opens at login" is not claimed: the note says "starts when you log in" only when the file says so; otherwise "runs in the background"), the owner, and a toggle. A user item whose program is missing says "its program is not on this Mac".
- All-users and system rows show no toggle. Their panel says what is true and where to go: "Open System Settings, then General, then Login Items. Changing it needs your password."
- The panel: title, owner, source in words ("starts for you", "starts for every user", "starts with the Mac"), memory now, and the fixed text of what is lost: "It will not start by itself next time. Anything that relies on it stops working until you switch it back on." It never says what the item does.
- Unknown items say "I do not know this one." plus the facts. There is no table of known items in this slice.

### Confirmation

- Flipped from the list, panel not yet seen for that item: the dialog "Switch off NAME?" with the fixed lost-text, **Switch off** and **Keep it on**. Overjoyed mood, as in the mockup.
- Flipped after the panel for that item was shown: acts at once, no dialog.
- Switching on never asks.
- The risk label on the panel is Careful.

### Privacy and results

- No new type goes into `CheckResult`, history or the report. The list is a transient value held by the page's model.
- Names (items, apps) are local data and may show on screen, as on Processes. Messages hold no path or file text.
- Nothing from this page enters the shareable report.

### Mockups

[startup.js](../../design/mockups/js/pages/startup.js) has the happy states. Add before building, using only the shared CSS and `js/components/`: not read yet, reading, nothing found, part of the list hidden (with the login items note), could not check (both reasons), switch failed, a user item whose program is missing, an item with no matching process ("not running"), and an unknown item. Also make the existing "For all users" panel show the instructions text above.

### Docs

- Feature list: Startup and background marked built in Group B (list, owning app, switch off); the alert for a new startup item stays Blocked in Group B, now waiting only on the alert's own task and the "seen before" list; the Startup row in the processes note is updated.

### Tests

Per conventions, only what a person would notice:
- One test through the model with made-up items: the list shows user, all-users and system items; only user items have a switch; flipping from the list asks, flipping from the panel acts at once, switching on never asks; a failed switch leaves the real state and says nothing changed.
- A safety test: a switch for a label that is not in the list, or for a non-user item, is refused and runs nothing.
- A privacy test: no path or argument in any text the page produces.
- One screen test drawing every page state above.

## Left to the builder

How the launch files are read and the disabled state is parsed; how an owning app is found from an executable; how `launchctl` is called and the user's domain is named; the exact words of each message; where the readers are registered; the list drawing.

## Calls made without the user (check these)

1. Startup reads three folders only: the user's agents, all users' agents and the daemons. Login items from System Settings are not readable and the page says so.
2. An item is listed only if its file says it starts by itself (runs at load or is kept alive).
3. A missing program is stated as "its program is not on this Mac", not "its app was removed" as the first mockup says; the mockup is changed to match.
4. Switch-off disables the item and does not stop what is running.
5. After every switch the list is read again, and the screen shows what that read says.
6. Memory is matched by executable name against the process list. More than one match is summed. No match is "not running".
7. No known-item explanations in this slice; unknown and known items alike get facts only.
8. The panel's lost-text is the same fixed words for every item.
9. The page reads on open and on "Read again", keeps nothing after it is left, and has no new limits in the settings file.
