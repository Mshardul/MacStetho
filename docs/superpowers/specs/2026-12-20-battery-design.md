---
role: spec
created: 2026-12-20
last_updated: 2026-12-20
status: approved
---

# Battery: health, drain, sleep and devices

A slice of [Group B: Live health](2026-12-14-feature-list.md). It adds the battery check and fills the Battery page. History, the home picture, the menu bar panel and the shareable report stop saying Battery is not built.

Screens start from [battery.html](../../design/mockups/battery.html). Where this doc and that mockup disagree, this doc wins, and the mockup is changed to match. The mockup still lacks the unhappy states; those are added before the page is built.

## Intent

The first Mac is a laptop. The user wants to know whether the battery is worn, what is using energy now, what is keeping the Mac awake, and whether a Bluetooth device is about to die. macOS shows some of this in several places, and none of it in the doctor's words. This slice answers those questions without claiming a day's battery drain that the Mac does not give us.

## Goals

- A **BatteryCheck** that reads whether this Mac has a battery, its health, charge, cycles, macOS condition, and the charge limit. It feeds the home picture, the doctor's mood, the menu bar panel, History and the shareable report.
- A **Battery** page (already in the side rail, now built): tiles, Capacity and Today's charge graphs, apps using the most energy now, what is keeping the Mac or the screen awake, and Bluetooth device batteries.
- **Live reads** on that page for energy, sleep and Bluetooth, on open and on Read again.
- Findings: worn battery, permanent failure, two charge limiters, and an app that has kept the Mac or the screen awake for 30 minutes.
- History stores capacity and charge, including timed points from the collector, and the page draws both graphs.
- Made-up data only. The real readers are written and compiled, never run by the author.

## Non-goals

- Temperatures (Low). They rely on undocumented interfaces.
- MacStetho's own charge limiter. The design doc forbids it.
- A day's or a week's drain per app. History does not keep per-app energy, and this slice does not add that store.
- Network, Disk, Apps, and the remaining Group B Good items.
- Quit, force quit, pause, and any button that implies them.
- A new alert type. Sleep and a worn battery show on the page, home and the panel. Notifications stay as they are.
- Bluetooth device batteries as findings that change the Mac's Battery mood. A low headphone is shown on the page only.
- Setting or changing the charge limit.

## Anti-goals

- Saying an app used a share of the battery, or "last 24 hours", without a measurement of that.
- Treating a Mac with no battery as "could not check". That would puzzle the doctor on a desktop for no fault.
- Treating a missing health condition, a missing charge limit, or a missing Bluetooth percent as healthy, unlimited, or full.
- Guessing why an app is using energy or holding sleep. The page names the app and the fact.
- A path, a device address, a serial number, or the charging file's contents in any message, finding, history point or report.
- Using a private framework, or `powermetrics`, to read the charge limit or per-app energy.
- Saying two charge limiters are present unless two active limiters were actually read.

## Constraints

- [CONVENTIONS.md](../../../CONVENTIONS.md) applies: reader protocols in `MacStethoCore`, real readers in `MacStethoSystem`, words in `MacStethoScreens`, drawing in `MacStethoUI`, mockups settled first with unhappy states, no path in any message.
- Real data is off limits while building (CLAUDE.md). Real behaviour is checked from a shareable report the user sends.
- The app stays under 100 MB in the background and 200 MB with the window open. The checkup reads battery counters and the charging file, not a process list. Energy ranking reads process energy only while the Battery page is open.
- Swift only, no new dependencies. The deployment target is macOS 27.
- Charge percent and power source stay on the existing public power-source read. Health capacities are read as milliamp-hours, never by treating Apple silicon `MaxCapacity` as a health figure.
- The charging file is a system file, not a file of the user's. It is read, never written. If it cannot be read, the limit is "could not check".

## Approaches

Decided with the author, one question at a time.

1. **Page and check together**, including the mockup's charge-limit views. Chosen over a page without a check, and over Must items only.
2. **Drain per app:** rank by processor energy while the page is open, labelled High, Medium or Low. Chosen over showing watts, and over adding a 24-hour energy store.
3. **Graphs:** save capacity and charge, and draw both. Chosen over Today's charge only, and over leaving graphs out.
4. **Worn battery:** needs attention when macOS reports a condition other than good, or capacity is under 80%. Serious on permanent failure. Chosen over condition only, and over capacity only.
5. **No battery:** the check succeeds, home says "No battery", the page still shows energy, sleep and Bluetooth. Chosen over "could not check", and over hiding Battery.
6. **Sleep:** list holders at once, and raise a finding after 30 minutes. Chosen over a bubble-only mockup, and over a finding with no wait.
7. **Charge limit:** read the world-readable powerd charging file. If it cannot be read, the tile says could not check. Optimized Battery Charging is shown when it holds, and is not counted as a second limiter. Chosen over the private PowerUI interface, and over leaving the Good items out.
8. **Split of work (chosen):** checkup for health; live page reads for energy, sleep and Bluetooth. Chosen over one checkup filling the whole page, and over a live page that owns every reading.

## Design

### Readers

Protocols in `MacStethoCore`. Real ones in `MacStethoSystem`. Each throws `ReadError` with a fixed reason.

| Reader | Gives |
|---|---|
| `BatteryHealthReading` | whether a built-in battery is present; charge percent; power source; charging or not; capacity percent of when new; cycle count; macOS health (`good`, `fair`, `poor`, or missing); macOS condition (`good`, `checkBattery`, `permanentFailure`, or missing) |
| `ChargeLimitReading` | the current limit percent if one is set; whether Optimized Battery Charging is holding; whether another app's limiter is active; or that the file could not be read |
| `EnergyRankingReading` | two samples a short time apart of per-process processor energy, with executable name, owning app, and whether the process could be read |
| `SleepHoldingReading` | processes that now prevent idle system sleep or idle display sleep, with executable name and owning app |
| `BluetoothBatteryReading` | connected devices that publish a battery percent, with the device's display name and percent. A device with no percent is listed as "not shown" |

`BatteryHealthReading` is used by the checkup, the collector's light sample (charge and power source already; capacity added), and the Battery page tiles. The page tiles and the healthy or worn title come from the last checkup, like Processor. **Read again** refreshes only the live lists. The other three page readers run when the Battery page opens, even before the first checkup, and on Read again.

Capacity percent is `min(100, round(full / design * 100))`, where `full` is nominal charge capacity, else the raw maximum, and both numbers are milliamp-hours. A missing design or full capacity leaves capacity unread. Cycle count may still be shown.

A Mac with no `AppleSmartBattery` is "no battery", not a failed read.

### BatteryCheck

`BatteryCheck` lives in a new `BatteryCheck` module, like `ProcessorCheck`.

- **No battery:** outcome checked, no finding, readings say `hasBattery = 0`. Home value "No battery". The doctor's mood ignores Battery.
- **Could not read health** on a Mac that should have a battery: `couldNotCheck` with the fixed reason. Home says "Could not check".
- **Needs attention** (`battery.worn`): capacity under the limit (default 80%), or macOS condition `checkBattery`, or health `fair` or `poor`. One finding, even if several of those are true. The explanation uses the numbers that were read, and says a repair shop can replace a battery. No button.
- **Serious** (`battery.failure`): condition `permanentFailure`.
- **Two charge limiters** (`battery.twoLimiters`, needs attention): a numeric charge limit is set, and another app's limiter is also active. Optimized Battery Charging is not a limiter for this finding. The explanation says they can fight, and to keep one. No button. MacStetho does not turn either off.
- **Charge limit unread:** no finding. The tile says "Could not check". This does not fail the whole check.
- **Optimized Battery Charging holding, no numeric limit:** the tile says "Held by Optimized Battery Charging", not "none set".
- A missing condition is not treated as good. If capacity was read, capacity still judges. If neither capacity nor condition was read, health is "could not check".
- Cycle count is shown and stored. It does not raise a finding: the design cycle count differs by model.
- **Readings:** has battery, charge percent, capacity percent, cycle count, charge limit percent if read. **Report lines:** numbers and categories only, such as `Battery  88% capacity, 214 cycles, 64% charged` or `Battery  no battery`. No app or device names.

Sleep findings are not produced by the checkup snapshot. They come from the collector's duration, below.

### Settings

A `battery` block in the settings file, validated like the others. A bad field uses its default and is reported.

| Limit | Default | Valid |
|---|---|---|
| capacity needs attention, percent | 80 | 50...95 |
| sleep hold before a finding, minutes | 30 | 5...240 |
| Bluetooth "charge soon", percent | 20 | 5...50 |
| energy samples and spacing | 2 samples, 1 second apart | 2...5 samples, 1...2 seconds |

High, Medium and Low are relative to the apps on the page, not a settings limit: the top app is High, an app at least half of the top is Medium, the rest Low. An app whose energy could not be read is left off the ranking, and the page says how many were not shown.

### Page

The page uses a split view like Processor. Subtitle: power source and charge, or "This Mac has no battery." Header button: **Read again** once the live lists are ready.

| State | What it shows |
|---|---|
| Not checked yet | live lists still read and show. Tiles and graphs say a checkup is needed. **Check now** runs the checkup |
| Checking | the usual progress |
| Healthy | title "Battery: healthy", tiles, graphs, energy list, sleep list, Bluetooth |
| Worn | title "Battery: service recommended" when the condition or capacity says so. No repair button |
| Two charge limiters | the doctor's warning. Tiles still show the macOS limit if it was read |
| No battery | no capacity, cycles, limit or battery graphs. Energy, sleep and Bluetooth still show. Title "Battery: no built-in battery" |
| Charge limit unread | the limit tile says "Could not check" |
| No Bluetooth devices | the Bluetooth heading and "I found no Bluetooth device that reports a battery." |
| Could not check health | tiles and the health title say so, with one reason from the fixed set and "Nothing was changed." Energy, sleep and Bluetooth still show. Retry re-runs the checkup |
| Live list could not be read | that list says so. The rest of the page still shows |

Tiles: Capacity ("of when new"), Charge cycles ("so far"), Charge limit ("set in macOS", "none set", "Held by Optimized Battery Charging", or "Could not check"). On a worn battery the capacity tile uses the bad tone.

Graphs: **Capacity** and **Today's charge**, same chart rules as Processor. Capacity uses saved capacity percents. Today's charge uses saved charge percents since local midnight. Below the minimum points, the empty chart says how many more it needs. A Mac with no battery draws neither graph.

**Using the most energy:** owning app name, High / Medium / Low, a bar. A row whose app is holding sleep says so in the note. Notes do not say "last 24 hours". Picking a row opens a detail panel: belongs to, energy rank, whether it is holding sleep, and "Show in Processes". No Quit.

**Keeping the Mac awake:** a short list of apps holding idle system sleep or idle display sleep, saying which. Empty: "Nothing is keeping your Mac awake." The doctor names the main holder when there is one.

**Bluetooth devices:** display name and percent. At or below the "charge soon" limit, the warn tone and "charge soon". The shareable report never gets these names.

The page does not poll. Leaving it drops the live lists.

### Home, mood, panel, report

- Home Battery part comes from `BatteryCheck`, like Processor. Values: capacity percent, "Service recommended", "No battery", "Could not check", or "Not built yet" only if the check is absent.
- A sleep-hold finding makes the Battery part strained, even if capacity is fine. Home may name the app. The doctor's mood follows that strained state.
- Mood uses Battery once the check exists. A no-battery Mac does not count Battery as troubled or unchecked, unless a sleep-hold finding is active.
- The menu bar Battery row shows charge percent, or "No battery", with the state's tone. A sleep-hold finding or a worn battery makes that row warn or bad. It no longer says "Not built yet". Network still does.
- The shareable report gains the Battery line of numbers, including a sleep-hold count if one is active. App names, sleep holders and Bluetooth names stay out.

### History and the collector

- A checkup point stores capacity percent, charge percent and cycle count when they were read. Missing is a gap, never zero.
- The collector's light sample already reads charge. Timed points store charge percent, and capacity percent when the slower health read succeeds. Capacity need not be read on every light tick; once per saved point is enough.
- `BackgroundPoint` today drops battery. This slice adds the battery keys, using the same names as the checkup so graphs stay continuous.
- Today's charge graph needs points from today. If monitoring is off and the user has not run a checkup, the empty chart says how many more points it needs.
- The collector also reads sleep holders on its process-read cadence (not on every light tick). It remembers when each owning app started holding. After the sleep-hold limit, it raises finding `battery.sleep.<name>` at needs attention, computed like other lasting problems. The finding clears when that app is no longer holding. Sleep during Mac sleep is not counted: the collector already stops while asleep.
- If monitoring is off, duration is counted only while the window or panel is open and the collector is sampling. The page still lists current holders.

### Privacy

- App names, process names and Bluetooth display names may show on the Battery page, as app names do on Processor.
- History stores battery numbers only. It does not store energy ranks, sleep holders or device names.
- Findings may name the owning app for sleep and for two limiters if a limiter's name was read. They never hold a path, address or serial.
- The charging file path never appears on screen.
- Device addresses from the registry are used only to tell devices apart while reading, then dropped.

### Mockups

Edit [battery.js](../../design/mockups/js/pages/battery.js). Keep Healthy, Today's charge, Worn, and Two charge limiters. Change energy notes so none say "last 24 hours". Add: not checked yet, could not check (both reasons), no battery, charge limit unread, no Bluetooth devices, a device with no percent, sleep list with two holders, sleep finding after 30 minutes, graphs with too few points, and a live list that could not be read. All styling stays in the shared CSS.

### Docs

- Feature list: Battery and sensors Must items marked built; charge limit and two-limiter warning marked built; temperatures stay Low.
- [History](2026-12-18-history-design.md) and [Menu bar and alerts](2026-12-19-menu-bar-and-alerts-design.md): the lines that say battery trends and the Battery panel row are later are updated to point here.
- Home tests that expect Battery "Not built yet" change with the check.

### Tests

Per conventions, only what a person would notice:

- One test through the model with made-up health: healthy, worn under 80%, service condition, permanent failure, no battery, health unread. Home, mood, page title and report line follow.
- Charge limit: one limiter shown; Optimized Battery Charging holding shows that hold and does not raise two limiters; a numeric limit plus another app raises the finding; unread file shows "Could not check" and does not fail health.
- Live page: energy ranks High/Medium/Low from made-up samples; sleep holders listed; Bluetooth low uses the warn tone; a missing percent says "not shown".
- Sleep finding appears only after the made-up clock passes 30 minutes, and clears when the hold ends.
- History: a checkup stores capacity and charge; the collector point includes them; graphs stay empty below the minimum points.
- Privacy: no path, address or serial in page text, findings or the report.
- Screen tests for every page state above.

## Left to the builder

Exact IOKit keys and fallbacks across battery layouts; how the charging file is parsed; how a second limiter is recognised inside that file; how process energy is grouped under an owning app; how a Bluetooth display name is read; chart downsampling for a year of capacity; exact words of each finding and empty state; where the check and readers are registered.

## Calls made without the user (check these)

1. High / Medium / Low are relative to the top app on the page, not fixed watt limits.
2. Cycle count is shown and never raises a finding.
3. Bluetooth "charge soon" is a page tone only, default 20%.
4. Two limiters means a numeric charge limit plus another app's limiter, both read from the charging file. Optimized Battery Charging is shown when it is holding, and does not count as a limiter. A limiter that never writes that file is not claimed.
5. Sleep duration uses the collector's process-read cadence, not a new timer.
6. No new notification type for sleep or a worn battery.
7. Capacity is read for each saved history point, not on every light tick.
8. The 80% capacity default matches the author's worn-battery rule and lives in the settings file.
9. Energy ranking groups helpers under the owning app, like Processor.
10. `BatteryCheck` is its own module, registered beside the other checks.
11. Opening the Battery page reads the live lists even before the first checkup. Health tiles wait for a checkup.
12. Health tiles stay on the last checkup. Read again refreshes energy, sleep and Bluetooth only.
13. A failed health read does not hide the live lists.
14. A sleep-hold finding makes Battery strained on home, in the mood, and on the panel. The report counts the hold and does not name the app.
