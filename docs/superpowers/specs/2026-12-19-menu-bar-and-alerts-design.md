---
role: spec
created: 2026-12-19
last_updated: 2026-12-19
status: approved
---

# Menu bar and alerts: background collector, menu bar item and notifications

Third slice of [Group B: Live health](2026-12-14-feature-list.md). It keeps MacStetho running in the menu bar after the window is closed, takes light readings in the background within a hard resource budget, saves timed points into [History](2026-12-18-history-design.md), and tells the user about serious problems that last. It is the "later slice" that History parked under *Non-goals*.

Screens are settled and approved in the mockups: [menubar.html](../../design/mockups/menubar.html) (icon, panel, background and alerts groups) and [settings.html](../../design/mockups/settings.html) (General and Alerts tabs). Where this doc and a mockup disagree, the mockup wins, except where *Calls made without the user* says otherwise.

## Intent

A checkup the user has to start cannot say that the disk filled overnight or that an app has been stuck for twenty minutes. The user asked for the app to stay in the menu bar after the window closes and to speak up about serious, lasting problems, **without becoming a load on the Mac it is meant to help**. Being light is a feature of equal weight to the alerts.

## Goals

- A **collector** that runs in the app process while the window is closed, samples cheaply and adaptively, judges what it reads, and feeds History and alerts.
- A **menu bar item** with the small dog and mood dot, and the panel under it (report only; Open MacStetho, Run checkup, Settings, Quit).
- **Alerts** as macOS notifications for two serious, lasting problems that have checks today: disk almost full and an app stuck on the processor. One alert per problem. Each type has its own switch.
- **Mute for today** for one problem, taken inside the app. Undo and Unmute.
- **Start at login** and the first-run **onboarding dialog**; the same questions asked later in the moment they matter if they were skipped.
- **Timed History points** from the collector, so the existing graphs fill without a checkup.
- A **resource budget** that is written down, enforced by design, tested with made-up data, and measurable by the author.

## Non-goals

- A scheduled **full** checkup. The collector reads light counters and a short process list; it does not run the engine on a timer. (Feature list: *Scheduled checkup*, still Low priority.)
- Alerts for a new MacStetho version. Self-update is not built. Its row in Settings says "Not built yet". The new startup-item alert is built in [New startup-item alert](2026-12-20-startup-alert-design.md).
- Alert actions on the notification, an own alert sound, and pausing apps. The design doc forbids buttons on notifications; every decision is taken in the app.
- A separate helper process or login item that outlives the app (see *Approaches*).
- Temperature trends, a later slice. Battery trends are built in [Battery](2026-12-20-battery-design.md), network trends in [Network](2026-12-20-network-design.md).
- Any decision taken from the panel. The panel only reports.

## Anti-goals

- A collector that uses noticeable processor, memory or battery on an 8 GB Mac, even if it works.
- Reading the full process list on every sample.
- Alerts that repeat, or that fire for something short or already muted.
- Words that sound like surveillance. The app says "check", never "watch" or "look" (CONVENTIONS *Words on screen*). It says what it reads: numbers such as processor and memory use.
- Starting anything at login, or asking for notification permission, without a yes.
- Saying a thing is fine when it was not read. A reading that could not be taken is "could not check", not "fine".

## Constraints

- [CONVENTIONS.md](../../../CONVENTIONS.md) applies, and so do the design doc's limits for the app's own use:

| Window closed (background) | Target | Hard limit |
|---|---|---|
| Memory | under 50 MB | under 100 MB |
| Processor, average | under 0.5% | under 1% |

- The window open limit (200 MB) is unchanged. Closing the window must release its screens and cached lists.
- Real data is off limits while building (CLAUDE.md). Sampler, power, login-item and notification code is written and compiled, never run by Claude. Real behaviour and the real budget are checked by the author with the shareable report (*Resource budget*).
- Swift only, no new dependencies. System frameworks are fine (ServiceManagement, UserNotifications, AppKit).
- Only `MacStethoSystem` and the app target touch the real Mac. Everything the collector decides works with made-up readings and a made-up clock, and without the interface.
- Existing safety rules stand: nothing is quit, deleted or paused without a click. An alert never carries a path or file contents.

## Approaches

Decided with the author, one question at a time.

1. **Where the collector lives.** Inside the app, as a menu bar item with a new module. Chosen over a separate login-item helper (two processes, more memory in total, a second thing to sign and update, and stronger than asked for) and over keeping it in `ScanModel` (ties watching to the window, so it dies when the window closes).
2. **Start at login.** Asked, never assumed. Chosen over on-by-default and over never.
3. **Sampling.** Adaptive: slower when the Mac is idle, on battery or in Low Power Mode, faster when a problem is seen or the panel is open. Chosen over a fixed 60 seconds and over a user setting. The Settings row "How often I check" shows "Automatic" and has no control.
4. **Dock icon.** Hidden while the window is closed, back while it is open. Chosen over always shown and always hidden.
5. **What "lasting" means.** Fixed defaults in code, tunable in the settings file (`background` block). Chosen over code only and over sliders in Settings.
6. **Repeats and muting.** One alert per problem, again only if the problem clears and returns. A "Mute for today" choice in the app, for **one problem** (for example one app), not the whole type. The type's switch in Settings remains the way to silence a whole type.
7. **When the questions are asked.** One onboarding dialog with a list of switches (nothing on by itself, more rows can be added), plus the same question asked in the moment it matters when it was skipped: login at the first close of the window, notification permission at the first serious problem.
8. **Wording.** "Check" for the background work, plus one line of reassurance in onboarding and Privacy: "I only read numbers such as processor and memory use."

## Design

### Modules

| Where | Part | Job |
|---|---|---|
| `MacStethoCollector` (new; depends on Core, Settings, History) | `LightSampler` (protocol) | one cheap reading of the Mac: processor use, memory pressure, swap, free disk, battery |
| | `Cadence` | pure function from a context (power source, Low Power Mode, problem seen, panel or window open, asleep) to the next interval |
| | `ProblemJudge` | turns readings into problems with a stable id, a start time and a state; applies "lasting" |
| | `AlertLedger` | which problems have already alerted, which are muted until when; decides what to deliver |
| | `Collector` | the loop; takes a clock, a sampler, a process source, a store and a deliverer, all injectable |
| `MacStethoSystem` | `SystemLightSampler`, `PowerContext`, `LoginItem` (ServiceManagement), `NotificationDelivery` (UserNotifications), `OwnCost` | the real implementations behind those protocols |
| `MacStethoScreens` | `MenuPanelContent`, `OnboardingContent`, `AlertWords` | what the panel, the dialogs and each alert say, in which words |
| `MacStethoUI` | menu bar item view, icon drawing, panel view, onboarding and close-window dialogs | draws plain values and sends commands |
| `MacStethoApp` | wiring: status item, activation policy, login and notification services | |

Checks stay point-in-time and never import the collector. The collector asks `ProcessorCheck` and `DiskSpaceCheck` to judge, so there is one definition of "stuck" and one of "disk almost full".

### The loop and its cost

One timer on a utility-priority queue, with leeway so macOS can coalesce wake-ups. It does nothing, and holds no timer, while the Mac sleeps or the display is off, and takes one sample on wake. It publishes to the interface only when something changed.

- **Light sample** (every tick): whole-Mac processor use, memory pressure and swap, free disk space, battery level and power source. Counters only. No process list.
- **Process read** (the expensive one): `ProcessorCheck`'s existing sampling, on one of these triggers and no other:
  1. every `processReadMinutes` (default 5) while monitoring is on, to find a stuck app;
  2. every normal interval while whole-Mac processor use is at or above the existing high limit;
  3. when a History point is due;
  4. when the window or panel is open on a page that shows processes.
- **Cadence tiers** (settings-file defaults, my calls): *fast* 15 s while the panel is open or a problem is being tracked; *normal* 60 s on power; *slow* 300 s on battery, in Low Power Mode, or under thermal pressure. A tier never goes below its floor. Ordering `fast ≤ normal ≤ slow` is validated.
- **Memory:** the collector keeps a ring of the last 120 light samples (a few kilobytes) and the process names it is tracking. Nothing else grows.
- **Closing the window** releases the screen caches and each page's process list. Results stay (small). The panel's *Run checkup* runs the normal checkup without the window.
- **The governor:** the collector measures its own resident memory and processor time (`OwnCost`). If its average over ten minutes is above the hard limit, it forces the slow tier and stops the optional process read until the average falls. This is silent in the interface and visible in the shareable report.

### History points from the collector

A point is saved every `historyMinutes` (default 15), built from the last light sample and a process read, using the same reading keys as a checkup so graphs stay continuous. A skipped read is a gap, never zero. Points are buffered in memory and the store is rewritten **at most once an hour**, and at sleep, quit and *Clear history*. A crash can lose up to an hour of points; nothing already saved is lost. The store protocol, key handling, retention, set-aside rules and trend rules in the History design stand. The point count grows to about 8,600 for 90 days; the size cap still applies and a point that does not fit stops saving, as before.

### Problems, alerts and muting

| Problem | Id | Becomes an alert when | Clears when |
|---|---|---|---|
| Disk almost full | `disk.full` | free space is below the existing *Serious* limit at every light sample for `diskMinutes` (default 10) | free space is back above *Needs attention* |
| An app is stuck | `processor.stuck.<name>.<start>` | the same process (name plus start time) is flagged stuck by `ProcessorCheck` at every process read over `stuckMinutes` (default 20) | two process reads in a row without it flagged, or it ends |

- **One alert per problem.** The ledger records that a problem has alerted. It alerts again only after the problem has cleared and returned.
- **Mute for today** mutes one problem id until the next local midnight, set from that problem's page in the app (the alert's click-through). It is stored with the other saved choices, expires by itself, shows in Settings under *Muted for today* with **Unmute**, and has **Undo** right after it is set. A muted problem still shows in the panel and the app; only the notification is skipped.
- **A cleared and returned problem** gets a new alert even if it was muted earlier today, because the mute was for that occurrence. (My call.)
- The alert type's switch in Settings stops all alerts of that type. A type with no source built (new version) shows "Not built yet" in place of its switch. The new startup-item alert is built in [New startup-item alert](2026-12-20-startup-alert-design.md).
- **Delivery:** a macOS notification with the doctor's picture in the matching mood, title and text from `AlertWords`, and only an alert id in its payload. No action buttons, standard sound. macOS applies Do Not Disturb and Focus. Clicking opens MacStetho at that problem's page; if the problem is gone, the page opens in its normal state and its usual words apply.
- **Permission** is asked through macOS only after the user said yes in the app (onboarding, or the in-the-moment question). If macOS refuses, Settings shows the *Alerts blocked by macOS* message and the panel carries the problem.

### Menu bar item and panel

- The icon is the approved small dog. The mood dot appears only for worried, pleading or puzzled, as in the mockups. The existing Colour/Grey choice applies (it was blocked on this item).
- The panel's rows come from the last light sample and the last judgement. A row for a check that is not built says "Not built yet" with no verdict (none today; Battery is built in [Battery](2026-12-20-battery-design.md), Network in [Network](2026-12-20-network-design.md)), which is not the same as "could not check". "Checked N minutes ago" is the age of the last reading it uses.
- The panel is open: fast tier, live values. Closed: nothing is drawn.
- The mood follows health through the existing mood rule and preference.

### Window, Dock and quitting

Closing the last window no longer quits the app (this replaces the comment in `MacStethoApp.swift`). The activation policy is *accessory* (no Dock icon) while no window is open and *regular* while one is. **Quit MacStetho** in the panel, or in the first-close dialog, stops the collector. Quitting flushes History.

### Onboarding and the questions

- **Onboarding dialog**, once, before the first checkup: three switches, none on by itself — *Check from the menu bar* (monitoring), *Open MacStetho at login*, *Tell me about serious problems* — with **Continue** and **Skip all**, and the line "I only read numbers such as processor and memory use. Nothing leaves your Mac." Continue applies the switches: it registers the login item, enables monitoring, enables the alert types and then asks macOS for notification permission. Skip all leaves everything off and the panel says so.
- **First close of the window**, once: if login is on, "I stay in the menu bar" with *Got it* and *Quit MacStetho*; if it is off (skipped or declined), "Keep checking after a restart?" with *Start at login* and *Not now*.
- **First serious problem with alerts not allowed**, once: the panel says "Alerts are off. Open MacStetho to allow them." and the app asks "May I speak up?" at the next window open.
- A question answered "Not now" is not asked again. Settings holds every switch.
- **Settings, General:** *Monitor in the background* (off: readings are live only while the panel or window is open; no history points, no alerts; the login item is turned off), *Open MacStetho at login* (a refusal by macOS shows *Login blocked by macOS*), *How often I check* (fixed "Automatic").

### Settings file: the `background` block

Read like the other blocks: a bad field uses its default and is reported; a block that makes no sense as a whole uses the last working one and is reported.

| Limit | Default | Valid |
|---|---|---|
| fast interval, seconds | 15 | 5...60 |
| normal interval, seconds | 60 | 30...300 |
| slow interval, seconds | 300 | 120...1800 |
| process read, minutes | 5 | 1...30 |
| history point, minutes | 15 | 5...120 |
| disk problem lasts, minutes | 10 | 1...60 |
| stuck app lasts, minutes | 20 | 5...120 |

`fast ≤ normal ≤ slow` must hold or the block is invalid as a whole. The *Needs attention* and *Serious* disk limits and the processor *high* limit are the existing ones.

### Resource budget

The collector's cost is a requirement with its own checks, not a hope:

1. **By design** (above): counters only on the tick, process reads on four triggers, timer leeway, no activity asleep, a bounded ring, window caches released on close, History rewritten at most hourly.
2. **By test, made-up clock and sampler** (*Tests*): in a simulated hour at each tier the number of light samples and process reads stays within a stated bound, and an idle Mac on battery makes no extra process reads.
3. **By the governor** (above), which backs off if the real cost is over the hard limit.
4. **By the author:** the shareable report gains two numbers about the app itself, its resident memory and its average processor use over the last hour, so the real budget can be checked without Claude running the app. They describe MacStetho only, not the user's Mac.

### Docs and housekeeping

- History design: line 30 (*Non-goals*) and line 56 (*Approaches*, item 1) gain "built in Menu bar and alerts".
- Feature list: *Menu bar and alerts* rows and the blocked items it unblocks (grey menu bar icon, the collector part of *Scheduled checkup* stays unbuilt).
- `Package.swift`: new target `MacStethoCollector` and its test target; `MacStethoSystem` and `MacStethoApp` depend on it. Check `.swiftlint.yml` and the module rules before adding the dependency edges.
- The "How often I check", alert and onboarding words are added to CONVENTIONS only if a new rule emerges; the "check, not watch" rule is already recorded in *Anti-goals* above and may be promoted there.

### Tests

Per conventions, only what a person would notice:

- **One collector test through a made-up clock and sampler:** a disk below the serious limit for `diskMinutes` alerts once and not again until it clears and returns; a stuck process alerts after `stuckMinutes` of reads, not before, and a burst does not; a muted problem is skipped, shows in the panel, and alerts again next day or after it returns; monitoring off samples nothing.
- **Cadence and budget:** each tier's samples and process reads in a simulated hour are within bound; battery, Low Power Mode and sleep slow or stop it; the governor forces slow when the made-up own cost is over the limit.
- **Privacy:** no alert or panel text holds a path or file contents; the alert payload is an id only.
- **History:** the collector's point has the same keys as a checkup's; a skipped read is a gap; the hourly flush also happens at sleep and quit.
- **One screen test per new state:** every panel state in the mockups, onboarding (all on, all skipped), both first-close dialogs, the in-the-moment alert question, *Muted for today*, *Login blocked by macOS*, *Monitoring off*, *Alerts blocked by macOS*.
- **The `background` settings fallback test.**

## Left to the builder

How the status item and panel are hosted (SwiftUI `MenuBarExtra` or AppKit), how the icon is drawn from the mockup's shapes, the system calls behind the light sample, power and thermal context, the exact way the governor measures its own cost, how the in-memory points are buffered, and the file names and registration of the new module.

## Calls made without the user (check these)

1. **Two alert types now, two later** (decided with the author). Disk almost full and stuck app were built first. The new startup-item alert is now built in [New startup-item alert](2026-12-20-startup-alert-design.md). The new-version row still shows "Not built yet".
2. **Panel rows for unbuilt checks** say "Not built yet" with no verdict. Battery is built in [Battery](2026-12-20-battery-design.md) and Network in [Network](2026-12-20-network-design.md).
3. **Cadence defaults:** 15 s, 60 s, 300 s, process read every 5 minutes, History point every 15 minutes.
4. **Lasting defaults:** disk 10 minutes, stuck app 20 minutes (the mockup's wording).
5. **Stuck detection uses process reads, not whole-Mac use.** One stuck process may be a small share of a many-core Mac, so the light sample cannot see it; a process read every 5 minutes can, at negligible cost.
6. **History is buffered and rewritten at most hourly** (decided with the author). A crash can lose up to an hour of points.
7. **The shareable report gains two self-numbers** (memory, average processor) (decided with the author). The report's fields are otherwise approved only.
8. **A muted problem alerts again if it clears and returns,** even the same day.
9. **App names appear in an alert** ("Photo tool is stuck"). Notification Center keeps the text on this Mac. The app name is read from the Mac, so this is named here as the place the design allows it.
10. **A click on an alert for a problem that is gone opens the page normally,** with no extra screen.
11. **The governor is silent in the interface** and visible only in the report.
12. **The real-Mac half is the author's to check:** login item approval, notification permission, the activation-policy change, sleep and wake, and the real budget. Claude does not run any of it.
