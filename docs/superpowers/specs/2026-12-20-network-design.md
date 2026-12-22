---
role: spec
created: 2026-12-20
last_updated: 2026-12-20
status: approved
---

# Network: use per app, trends, and connections

A slice of [Group B: Live health](2026-12-14-feature-list.md). It adds the network check and fills the Network page. History, the menu bar panel and the shareable report stop saying Network is not built.

Screens start from [network.html](../../design/mockups/network.html). Where this doc and that mockup disagree, this doc wins, and the mockup is changed to match. The mockup still has Quit buttons and lacks the unhappy states; those are changed before the page is built.

## Intent

The user wants to know who used the network today, whether traffic is busy now, and who an app is talking to. Activity Monitor shows some of this, with no doctor's words and with lookups this app will not do. This slice answers those questions, flags a helper that kept downloading after its app closed, and never looks up who an address belongs to.

## Goals

- A **NetworkCheck** that reads whole-Mac traffic and today's bytes per app. It feeds the doctor's mood, the menu bar panel, History and the shareable report.
- A **Network** page (already in the side rail, now built): live down and up rate, today's total, a traffic graph, apps ranked by bytes today, and a detail panel with that app's current connections as addresses.
- **Day totals and whole-Mac traffic** collected in the background on the existing collector cadence, so a day total can grow while the window is closed.
- **Live connections** read when the Network page opens and on Read again. They are not collected in the background in this slice.
- A finding when a helper whose app is closed has moved at least a set amount while that app was closed. The page still shows the app's full day total, with the open and closed split.
- History stores whole-Mac traffic, including timed points from the collector, and the page draws the graph.
- Made-up data only. The real readers are written and compiled, never run by the author.

## Non-goals

- Quit, force quit, pause, network blocking, and any button that implies them. Quit waits on the treatment flow in Group C.
- Background collection of connections. The user wants that later, on the same light collector loop. This slice reads connections only while the Network page is open.
- Temperatures, Disk, Apps, and the remaining Group B Good items.
- A new alert type. A leftover download shows on the page, in the mood, and on the panel. Notifications stay as they are.
- Looking up a host name, a site, or who owns an address.
- Putting Network on the home picture. Home stays Processor, Memory, Disk and Battery, as the mockup already draws it.
- The shareable-report names checkbox, and specialist checkups.

## Anti-goals

- Saying an app used bytes today without a recorded sample of that.
- Treating a partial day as a full day.
- Treating a missing rate, a missing day total, or a refused connection list as zero, idle, or healthy.
- Guessing why an app used the network. The page names the app and the bytes.
- A path, a host name, or a looked-up owner in any message, finding, history point or report.
- Using the private NetworkStatistics framework, or any other private interface, to read per-app bytes.
- Running `nettop` on every light tick, or letting a stuck `nettop` hold the collector.
- Putting connection addresses into history, findings, or the shareable report.

## Constraints

- [CONVENTIONS.md](../../../CONVENTIONS.md) applies: reader protocols in `MacStethoCore`, real readers in `MacStethoSystem`, words in `MacStethoScreens`, drawing in `MacStethoUI`, mockups settled first with unhappy states, no path in any message.
- Real data is off limits while building (CLAUDE.md). Real behaviour is checked from a shareable report the user sends.
- The app stays under 100 MB and under 1% processor in the background, and under 200 MB with the window open. Whole-Mac counters ride the light sample. Per-app bytes ride the process-read cadence. Connections are read only while the Network page is open.
- The collector's cadence, sleep stop, and governor stay as they are. If the governor has stopped optional process reads, it also skips the `nettop` read. A skipped read is a gap, never zero.
- Swift only, no new dependencies. The deployment target is macOS 27.
- Public interfaces only: interface counters, `/usr/bin/nettop`, and libproc. `nettop` is Apple's own client of the same counters Activity Monitor uses.
- The internet is not used. Addresses are shown as numbers. No DNS lookup.

## Approaches

Decided with the author, one question at a time.

1. **Must items plus connections.** Use per app, trends, and current connections as addresses. Chosen over Must only, and over the full mockup with Quit.
2. **Judge like Processor.** A finding when a helper's traffic looks wrong. Chosen over show-only, and over judging only lasting heavy use.
3. **Rank by bytes today**, with the live rate in the title. Chosen over bytes since each process started, and over current rate only.
4. **Incomplete day shown as incomplete.** Chosen over falling back to process-start totals, and over hiding day totals when monitoring is off.
5. **Leftover finding by bytes today**, above a floor. Chosen over live-only, and over a wait.
5b. **Show every app's bytes today**, with a split of bytes while the owning app was open and bytes while it was closed. The split may be approximate. The leftover finding uses the closed portion. Chosen over hiding the open-app traffic, and over judging the whole-day total.
6. **Connections on page open and Read again**, for this slice. Chosen over every checkup, and over both. Long-term, live lists should be collected in the background, still inside the battery budget.
7. **Background work in this slice:** only day totals and whole-Mac traffic. Connections stay on the page. Chosen over background connections now, and over page-only Network.
8. **Public tools only:** interface counters, `nettop` on the slow cadence, names resolved by process id, libproc for connections. Chosen over private NetworkStatistics, and over per-app bytes only while the page is open.

## Design

### Readers

Protocols in `MacStethoCore`. Real ones in `MacStethoSystem`. Each throws `ReadError` with a fixed reason.

| Reader | Gives |
|---|---|
| `InterfaceTrafficReading` | whole-Mac bytes received and sent, as 64-bit counters, summed across interfaces that are up. Loopback is left out |
| `AppTrafficReading` | one `nettop` sample: process id, bytes received and sent since that process started. The real reader runs `/usr/bin/nettop` with DNS lookups off, a timeout, and one run at a time. Names from `nettop` are ignored; the process id is resolved through the existing process listing to the full executable name, owning app, start time, and whether it is part of macOS |
| `ConnectionReading` | current connections for the processes of one owning app, or of one unowned process: remote address and port, local port, TCP or UDP, and whether the process could be read. Listening sockets are left out; those stay on the Processes Ports view |

`InterfaceTrafficReading` is used by the light sample, the checkup, and the Network page title. Two samples a short time apart give the live down and up rate.

`AppTrafficReading` is used by the collector on the process-read cadence, by the checkup, and when the Network page opens. The day ledger, below, turns successive samples into today's bytes.

`ConnectionReading` extends the libproc socket read Processes already uses for listening ports. It runs when the Network page opens, even before the first checkup, and on Read again. It does not run in the checkup or the collector.

A process `nettop` does not list has no network row. A process whose files libproc refuses is listed with connections "not shown", never as none.

### Day ledger

Today's bytes cannot come from a single `nettop` sample: those counters are since each process started.

The collector, the checkup, and an open Network page each add samples to a **day ledger**:

- Identity is process name plus start time, the same as History.
- The first sighting of a process today stores its counters as a baseline and adds nothing. Bytes before MacStetho first saw the process today are not claimed.
- A later sample adds the rise since the last sample of that same identity. A fall means the process restarted or the counter reset; the new value becomes the new baseline, and the fall is not counted as traffic.
- Bytes are grouped under the owning app when there is one, otherwise under the process name.
- Each rise is also split into **while the owning app was open** and **while it was closed**. At each sample the ledger reads whether that owning app is running. The rise since the previous sample is counted as closed if the app is closed now, and as open if it is open now. If the app opened or closed between two samples, the whole interval follows the state at the later sample. That split is an approximation, and the page says "about" when it shows the closed portion. An unowned process has no split.
- The ledger is private, owner-only, and reset at local midnight. It survives an app restart. **Clear history** clears it with the history.
- The ledger is not the history store. History keeps whole-Mac numbers. The ledger keeps today's per-app bytes and the names needed to show them.

Whole-Mac bytes today use the same kind of ledger, fed by `InterfaceTrafficReading`: a midnight baseline of the interface counters, then the rise since that baseline. A counter that falls is a new baseline. The whole-Mac total is not the sum of the per-app rows.

The day is **incomplete** when any of these is true: the first sample of the local day is later than one process-read interval after midnight, not counting time the Mac was asleep; a gap longer than twice the process-read interval happened while recording was on and the Mac was awake; or recording was off for part of the awake day. Sleep and display-off are expected pauses. They do not mark the day incomplete. The page says so when the day is incomplete. It still shows the bytes that were recorded.

If monitoring is off, samples are taken only while the window or panel is open and the collector is sampling, and on a checkup. The day is then usually incomplete, and the page says so.

### NetworkCheck

`NetworkCheck` lives in a new `NetworkCheck` module, like `BatteryCheck`.

- It takes two interface samples for the live rate, one `nettop` sample into the day ledger, and then judges the ledger.
- **Could not read** interface counters or `nettop`: `couldNotCheck` with the fixed reason. The page title says "Could not check".
- **Leftover download** (`network.leftover.<owner>`, needs attention): a helper that is not part of macOS, whose owning app is closed (`OwnerApp.app` with `isRunning` false), and whose owning app has at least the leftover floor in bytes recorded while that app was closed. One finding per owning app, even if several helpers belong to it. At most 3, busiest closed portion first. The explanation names the helper or app, the closed app, the bytes recorded today, and about how many of those were while the app was closed. It does not name addresses. No button. The user can quit it by hand in Activity Monitor.
- **System processes** are explained, never flagged as leftover.
- A busy app whose own app is open is shown, never flagged, just for being busy.
- **Readings:** bytes received today, bytes sent today, live receive rate, live send rate, leftover count, whether the day is incomplete. **Report lines:** numbers and categories only, such as `Network  4.1 GB today, 2.4 MB/s down, 0.8 MB/s up` or `Network  1.2 GB today so far, day incomplete`. No app names and no addresses.
- Finding ids are stable across checkups, keyed on the owning app's name, so they can be ignored.

### Settings

A `network` block in the settings file, validated like the others. A bad field uses its default and is reported.

| Limit | Default | Valid |
|---|---|---|
| leftover floor, megabytes while the app was closed | 50 | 1...10_000 |
| rate samples and spacing | 2 samples, 1 second apart | 2...5 samples, 1...2 seconds |
| `nettop` timeout, seconds | 8 | 3...20 |

The leftover floor is 50 MB so tiny background chatter stays off the list. The mockup's 640 MB case still flags.

### Page

The page uses a split view like Processor. Title: live rate, such as "Network: 2.4 MB/s down, 0.8 MB/s up". Subtitle: today's total, such as "4.1 GB today.", or "1.2 GB today so far. This day's count is incomplete." Header button: **Read again** once the live reads are ready.

| State | What it shows |
|---|---|
| Not checked yet | live rate, day list and connections still read and show. The graph says a checkup is needed if history has too few points. **Check now** runs the checkup |
| Checking | the usual progress |
| Healthy | title with the live rate, graph, apps by bytes today, doctor names who used the most |
| Incomplete day | the subtitle says the day is incomplete. The list still ranks what was recorded |
| Leftover download | the row uses the warn tone and shows the day's total plus about how much was while the app was closed. The doctor explains the finding |
| No traffic today | the list heading and "I have recorded no network use today." |
| Could not check | title and list say so, with one reason from the fixed set and "Nothing was changed." Retry re-runs the checkup. Connections still try to read |
| Connections could not be read | the detail panel says so. The rest of the page still shows |
| Graph with too few points | the empty chart says how many more points it needs |

The list ranks owning apps, or unowned processes, by bytes today. A row shows the name, a bar, and the day's total. When that owning app was closed for any recorded part of the day, the note also says about how much was while it was open and about how much while it was closed. Other notes: "today", "uploading now" or "downloading now" when the live rate for that app is the busiest on the page, and the leftover tone when a finding is open.

Picking a row opens a detail panel: belongs to, bytes today, about how much while the app was open, about how much while it was closed, sent and received, current connections as `address:port`, and "Show in Processes". No Quit. Addresses are the remote numeric address. A connection with no remote address is left off. An app with no current connection says "No connection right now."

The doctor bubble on the healthy page says who used the most today, and: "I only count bytes and show addresses. I never look up who they belong to, and nothing leaves this Mac."

The page does not poll. Leaving it drops the connection list. Day totals stay in the ledger.

### Home, mood, panel, report

- Home's picture does not gain a Network part.
- A leftover-download finding makes the doctor's mood follow Network as strained, even though Network is not on the picture. A Network "could not check" also counts, like other checks.
- The menu bar Network row shows the live rate from the last light sample, such as "2.4 MB/s down". A leftover-download finding makes that row warn. It no longer says "Not built yet". A failed read says "Could not check".
- The shareable report gains the Network line of numbers. App names and addresses stay out.

### History and the collector

- A checkup point stores whole-Mac bytes received and sent today when they were read, and the live rates. Missing is a gap, never zero.
- The light sample gains whole-Mac interface counters. The live rate is the rise since the previous light sample, divided by the time between them. The first sample after launch or wake has counters and no rate. The same sample updates the whole-Mac day ledger.
- Timed points store the live rates and today's whole-Mac bytes, using the same names as the checkup so the graph stays continuous.
- On the process-read cadence the collector also re-judges leftover-download findings from the day ledger and which owning apps are closed. A finding appears when the leftover rule is met, and clears when that owning app is open again or no helper of that app is still running. Mood and the menu bar row follow that judgement, including while the window is closed.
- The graph is whole-Mac traffic: receive plus send rate, or bytes over the chosen span, matching the mockup's Traffic chart. Same chart rules as Processor. Below the minimum points, the empty chart says how many more it needs.
- On the process-read cadence the collector also runs `nettop` and updates the day ledger. It does not store per-app bytes or addresses in history.
- `nettop` is one of the optional process reads. The governor may skip it. Sleep stops it. One run at a time; a run that passes the timeout is stopped and counted as could not read.
- History design's line that Network over time is later is updated to point here. Menu bar design's line that the Network row is not built is updated to point here.

### Privacy

- App names and process names may show on the Network page, as they do on Processor.
- Connection addresses may show on the Network page only.
- History stores whole-Mac network numbers only. It does not store app names, process names, or addresses.
- The day ledger may store app and process names, because it is private and never sent.
- Findings may name the helper and the closed owning app. They never hold an address, a host name, or a path.
- The shareable report never gets names or addresses.
- `nettop` is run with lookups off. Its output is parsed for process ids and byte counts only.

### Mockups

Edit [network.js](../../design/mockups/js/pages/network.js). Keep Per app and App picked. Remove Quit and Force quit. Add "Show in Processes". On a row whose app was closed for part of the day, show the open and closed split. Add: not checked yet, incomplete day, leftover finding, no traffic today, could not check (both reasons), connections unread, no connection right now, graph with too few points, and monitoring off. All styling stays in the shared CSS.

### Docs

- Feature list: Network Must items marked built; current connections per app marked built.
- [History](2026-12-18-history-design.md) and [Menu bar and alerts](2026-12-19-menu-bar-and-alerts-design.md): the lines that say Network is later are updated to point here.
- Tests that expect Network "Not built yet" change with the check.

### Tests

Per conventions, only what a person would notice:

- One test through the model with made-up traffic: healthy ranking by bytes today, leftover closed app over the floor, leftover under the floor not flagged, system process not flagged, busy open app not flagged, could not check. Mood, page title, panel row and report line follow.
- Day ledger: first sighting adds nothing; a rise adds; a restart is a new baseline; midnight resets; a late first sample marks the day incomplete; a rise while the owning app is closed counts toward the closed portion; a rise while it is open counts toward the open portion.
- Leftover finding uses the closed portion against the floor, not the whole-day total.
- Connections: made-up sockets show as addresses; a listening socket is left off; a refused read says "not shown"; no DNS name appears.
- History: a checkup stores whole-Mac network numbers; the collector point includes the live rate; the graph stays empty below the minimum points.
- Collector budget: in a simulated hour, `nettop` runs only on the process-read cadence, and a governor that has stopped process reads also skips `nettop`.
- Privacy: no address, host name or path in findings, history, or the report.
- Screen tests for every page state above.

## Left to the builder

Exact interface-counter API and which interfaces count as up; how `nettop` is launched, timed out and parsed, including column order and non-UTF-8 names; how a UDP socket with a remote address is recognised; where the day ledger file lives beside the history folder; chart downsampling; exact words of each finding and empty state; where the check and readers are registered.

## Calls made without the user (check these)

1. Leftover floor default is 50 MB while the app was closed, in the settings file.
2. Day ledger identity is process name plus start time; rows are grouped under the owning app.
3. Bytes before MacStetho first saw a process today are not claimed.
4. Network is not added to the home picture. A leftover finding still changes the doctor's mood.
5. The menu bar row shows the live down rate, not today's total.
6. History stores whole-Mac network numbers only. Per-app bytes stay in the day ledger.
7. Connections include TCP and UDP sockets that have a remote address. Listening sockets stay on Processes.
8. `nettop` timeout default is 8 seconds.
9. At most 3 leftover-download findings, busiest closed portion first.
10. `NetworkCheck` is its own module, registered beside the other checks.
11. Opening the Network page reads the live rate, day list and connections even before the first checkup.
12. Read again refreshes the live rate, the day list and connections.
13. A failed checkup read does not hide a successful connection list.
14. No new notification type for a leftover download.
15. Clear history also clears the day ledger.
16. Loopback traffic is left out of whole-Mac totals. Per-app `nettop` figures may still include loopback; the page does not claim the per-app rows add up to the interface total.
17. Whole-Mac bytes today come from interface counters and a midnight baseline, not from adding the per-app rows.
18. Sleep and display-off do not mark the day incomplete.
19. The collector re-judges leftover-download findings on the process-read cadence. A finding clears when the owning app is open again or no helper of that app is still running.
20. The open/closed split attributes each sample interval to the owning app's state at the later sample. The page says "about" for the closed portion.
