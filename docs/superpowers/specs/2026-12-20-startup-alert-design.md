---
role: spec
created: 2026-12-20
last_updated: 2026-12-20
status: approved
---

# New startup-item alert

A slice of [Group B: Live health](2026-12-14-feature-list.md). It tells the user when something new will start with the Mac or at login. It is the alert the [Startup design](2026-12-20-startup-design.md) parked under *Non-goals*, and the Settings row that [Menu bar and alerts](2026-12-19-menu-bar-and-alerts-design.md) left as "Not built yet".

The mockup notification is already in [menubar.html](../../design/mockups/menubar.html): title "Something new starts with your Mac", text "Photo tool added an updater that runs in the background." The Settings mockup already has the switch. Where this doc and a mockup disagree, this doc wins, and the mockup is changed to match.

## Intent

An updater or helper can add itself to the launch folders without the user opening anything. The Startup page shows the list, but only if they go there. This alert speaks up the first time a listed item is switched on, so they can look before the next login.

## Goals

- A background read of the same three launch folders the Startup page uses, while monitoring is on.
- A saved list of item labels that have already been seen switched on.
- One macOS notification per newly switched-on item, with its own Settings switch.
- A click that opens MacStetho on the Startup page with that item picked.
- Made-up data only. The real reader is the existing one, compiled and never run by the author.

## Non-goals

- Login items added in System Settings by other apps. The Startup page does not list them, and this alert cannot see them either. The page's existing note still says so.
- Security judgement ("suspicious startup items" is Security health).
- A mark on the Startup page for a new item. The list stays as it is.
- Mute for today. Each item alerts once; there is no lasting problem to mute.
- A row in the menu bar panel, and any change to the doctor's mood. This is an event, not a lasting problem.
- The update-ready alert.
- Anything in history, the shareable report, or a checkup result. Startup names stay out of those, as the Startup design requires.
- Checking while monitoring is off, or while the Mac is asleep.

## Anti-goals

- Alerting for every item already on the Mac the first time this ships.
- Alerting again for an item that was seen switched on, even if it later goes away and comes back.
- Guessing what an item does. The notification names the item and, when known, the owning app. It never says the item is unwanted.
- A path, an argument or a file's contents in the notification, the seen list's on-screen words, or any message.
- Overwriting a seen list that cannot be read.
- Saying a check ran when the folders could not be read.

## Constraints

- [CONVENTIONS.md](../../../CONVENTIONS.md) applies. The Startup reader stays behind `StartupReading`. Words stay in `MacStethoScreens`. Only `MacStethoSystem` and the app target touch the real Mac.
- Real data is off limits while building (CLAUDE.md).
- The app stays under 100 MB in the background and 200 MB with the window open. The launch-folder read is a few files, not a process list. It still skips while asleep and while the governor is over budget.
- When a safety list cannot be read, the app shows more and does less: an unreadable seen list sends no alerts and is left alone.
- An alert never carries a path. The notification payload is an id only, as today.

## Approaches

Decided with the author, one question at a time.

1. **When to look.** In the background, while monitoring is on. Chosen over only when the Startup page is open (too late) and over only at a checkup (a helper installed overnight waits).
2. **Which items.** Any item the Startup page lists that is switched on: user, all users, or system. Chosen over every listed item including switched-off ones, and over the user's own agents only.
3. **First time on.** Alert the first time an item is seen switched on, even if it was seen earlier while switched off. Chosen over alerting only for a never-seen label, and over alerting every time it goes from off to on.
4. **Several at once.** One notification per item. Chosen over one summary and over alerting only for the first.
5. **Click.** The Startup page, with that item picked. Chosen over the list with nothing picked, and over home.
6. **Gone and back.** Once seen switched on, never alert again. Chosen over treating a return as new.
7. **Opening the Startup page.** Does not mark items as seen and does not silence a later notification. Chosen over treating a page visit as enough.
8. **The page itself.** No "new" mark. Chosen over marking until picked or until the notification is clicked.
9. **How it is built.** The existing collector reads the Startup list on a slow beat and uses the current alert delivery. Chosen over reading only when processes are already read, and over a separate timer.

## Design

### What "seen" means

The seen list holds labels of items that have been seen **switched on**. A label is added:

- on the first successful read after this ships (the silent baseline: every item that is on at that moment);
- on a later successful read, for each item that is on and whose label is not yet in the list.

An item that is listed but switched off is not added. If it is later switched on, that is its first time on, and it alerts (unless this is still the baseline read).

A label stays in the list if the item later disappears or is switched off. Coming back switched on does not alert.

The first successful read is the baseline only when no readable seen list exists yet. A failed read does not create a baseline. After a baseline, a failed read changes nothing.

### When a read happens

The collector already ticks on its cadence. While `recording` is true (monitoring on) and the Mac is not asleep:

- Read the Startup list when `startupReadMinutes` have passed since the last successful or attempted startup read, default 15.
- Skip the read while the governor is over budget.
- Do not read on every light tick.

The Startup page's own read is unchanged: on open and on "Read again", dropped when the page is left. That read does not write the seen list.

### Collector and delivery

`Collector` takes a `StartupReading` and a seen-list store, both injectable.

On a due startup read:

1. Load the seen list. If the file exists and cannot be read, stop: no baseline, no alerts, file left alone.
2. Read the Startup list. If that throws, stop. Do not treat missing items as gone.
3. If there is no seen list yet, write the labels of every item that is on, and send nothing.
4. Otherwise, for each item that is on and whose label is not in the list: remember it as due, then add its label to the list.
5. Write the seen list. If the write fails, send nothing.
6. If this alert type is switched on, and alerts are allowed, deliver one problem per due item. If the type is switched off, still write the list, and send nothing. Turning the switch on later does not flood.

`Problem.Kind` gains `newStartup`. The problem id is `startup.new.` plus the item's label. `subject` is the item's display name. The owning app's name and the source travel with the problem so the words can be made; they never go in the payload.

The existing ledger still delivers a problem once. The seen list is what stops a later tick from raising the same item again. The ledger's "cleared and returned" rule does not apply: a new-startup problem is not kept as a lasting problem after it has been delivered.

Onboarding's "Tell me about serious problems" turns this type on with the other two. The saved choice defaults to on, including for a preferences file written before this choice existed. Settings shows a live switch titled "Something new starts with your Mac", note "A new login or background item." The update-ready row stays "Not built yet".

If alerts are off at the first of these notifications, the existing "May I speak up?" path runs, as for a full disk.

### Words

Title, always: "Something new starts with your Mac".

Text:

| Case | Text |
|---|---|
| Owning app known | "{Owner} added {name}." |
| No owning app, or owner unknown | "{name} now starts on its own." |

The mockup's longer line ("that runs in the background") is shortened so the words stay true for an item that starts with the Mac as well as one that starts at login. The mockup is changed to match.

The doctor's picture uses the worried mood, or content if the mood preference is off, as the other alerts do.

### Click

The notification payload is the problem id. A click opens the window if needed, selects Startup, and after the page's read is ready, picks that label. If the item is no longer in the list, the page opens in its normal state with nothing picked, as a gone stuck-app alert opens Processor normally.

### The seen list file

A private file beside the preferences: `MacStetho/startup-seen.json` in Application Support, owner-only folder and file, written in one step, never written over if it cannot be read. Same rules as `PrivateFile`. It holds a version, a flag that the baseline has been taken, and the set of labels. Labels are local names, like the process names already stored in mute ids. The file is not encrypted, matching preferences. It is never copied into the report or history.

Clearing history does not clear this list. There is no screen to clear it in this slice.

### Settings file

The `background` block gains `startupReadMinutes`, default 15, valid 5...120. A bad field uses its default and is reported, as the other limits do.

### Budget

In a simulated hour with monitoring on, the number of startup reads stays within the bound set by `startupReadMinutes` (at most five at the default, plus one at the start). Battery and Low Power Mode do not add extra reads. Sleep makes none. The governor over budget makes none.

### Mockups

- [menubar.html](../../design/mockups/menubar.html): change the new-startup notification text to the words above. Add a view for the click: Startup open, that item picked.
- [settings.html](../../design/mockups/settings.html): the switch is already there. No change unless the note differs.
- [startup.html](../../design/mockups/startup.html): no new-item mark. If a click-from-alert state is easier to show here than on the menu bar page, add it: list ready, one item picked.

### Docs

- Feature list: the blocked row "Alert for a new startup item" is removed; the Good item is marked built.
- [Startup design](2026-12-20-startup-design.md): the non-goal line gains "built in New startup-item alert".
- [Menu bar and alerts](2026-12-19-menu-bar-and-alerts-design.md): the non-goal about this alert gains the same note; the Settings row is no longer "Not built yet".

### Tests

Per conventions, only what a person would notice:

- One collector test with a made-up reader, clock and seen list: the first successful read alerts nothing and records items that are on; a later item that is on alerts once; an item first seen off and later on alerts once; an item seen on, then gone, then back on, does not alert; two new items in one read give two notifications; the type switched off records without notifying; an unreadable seen list notifies nothing and is not overwritten; a failed folder read notifies nothing; monitoring off reads nothing.
- Privacy: no notification text or payload holds a path; the payload is the id only; the report and history gain nothing from this slice.
- Click: opens Startup and picks the item; a missing item opens the page with nothing picked.
- Settings: the row is a live switch; the update-ready row still says "Not built yet".
- The `startupReadMinutes` fallback, and the bound on reads in a simulated hour.

## Left to the builder

How the seen-list store is named in code; how the pending pick waits for the Startup read; how owner and source travel on `Problem` without putting a path in the id; the exact Settings note if the mockup's note is kept; file names.

## Calls made without the user (check these)

1. **Read every 15 minutes** while monitoring is on, tunable in the settings file. The folders are cheap to read; 15 minutes is soon enough for something that matters at the next login.
2. **The first successful read is a silent baseline**, including items that are on at that moment.
3. **Onboarding's yes turns this type on** with the other alerts. The saved switch defaults to on.
4. **The seen list is written before any notification is sent.** A failed write sends nothing, so a later read can try again.
5. **Unreadable launch files** are ignored for this alert: they are not treated as new, and they are not treated as gone.
6. **No mute for today, no panel row, no mood change.**
7. **The seen list is owner-only and not encrypted**, like preferences. Clearing history does not clear it.
8. **Notification text** names the owner and the item, or the item alone. It does not say what the item does.
9. **System Settings login items** stay out of scope, as on the Startup page.
