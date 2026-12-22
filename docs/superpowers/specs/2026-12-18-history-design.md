---
role: spec
created: 2026-12-18
last_updated: 2026-12-18
status: approved
---

# History and trends: private store, graphs and Record tab

Second slice of [Group B: Live health](2026-12-14-feature-list.md). It stores what each checkup read, encrypted and private to the app, and draws it back as trends. It follows [Processor and Memory](2026-12-17-processor-memory-design.md), whose *Waits on History* items it unblocks, and it is the "own design" that spec parked under *Private local data and a shareable export*.

## Intent

A single reading says what is happening now. It cannot say that a swap file has grown for three days, or that a development server has held 1.1 GB since Tuesday. History turns each checkup into a point on a line, so the doctor can say what changed and the user can see it.

The store is local, encrypted, for the user only, and cleaned up on time. It holds numbers and the names of busy processes. The user decided that names in this private store are not a concern; the rules for anything shareable stay as they were.

## Goals

- A store of past checkups: whole-Mac readings plus the busiest few processes for each. Encrypted at rest, owner-only, with the key in the Keychain.
- Retention by age (default 90 days) with a size cap (default 50 MB), both in the settings file.
- Trends drawn on the Processor and Memory pages from stored points, replacing the "Trends need a few days of notes" card once there are enough points.
- A history tab under Record, built from the same points, where the user sees what is kept and can clear it.
- Trend findings: swap trend and steady growth (a process whose memory rises over several points).
- A test of the key handling and of the signing certificate (see *Key-handling and signing test*).
- The private/export split written down as rules, so later work keeps to them.

## Non-goals

- A background collector, a timed checkup and the menu bar. They are the next slice, [Menu bar and alerts](2026-12-19-menu-bar-and-alerts-design.md), which also adds timed points and the hourly rewrite. This slice records **one point per checkup the user runs**.
- An "Export history" action or an exports folder in code. Only its rules are written here (*Exports: rules only*).
- Summarising old points into daily averages. It is needed only when the timed checkup makes the store grow, and the store's protocol leaves room for it.
- Per-process history for every process. Only the busiest few are kept.
- Disk growth over time. Network traffic is stored in [Network](2026-12-20-network-design.md). Battery capacity and charge are stored in [Battery](2026-12-20-battery-design.md).

## Anti-goals

- Claiming that AI tools or other programs cannot read the history. The app says what it does: encrypted, owner-only, left out of backups. macOS cannot stop another program running as the same user from asking for the same Keychain item.
- Drawing a trend from one or two points, or saying "growing" without a measurement behind it.
- A check that reads its own past. Checks stay point-in-time and testable with made-up facts.
- Overwriting or deleting a history file that cannot be read, or shelving a good history because the Keychain was only temporarily unavailable.
- Anything shareable (the report, a future export) carrying process or app names without the user's tick. The private store is not shareable and is never sent anywhere.

## Constraints

- [CONVENTIONS.md](../../../CONVENTIONS.md) applies. The store is read and written through a protocol so tests use a made-up store. Only `MacStethoSystem` and the app target touch the real Mac, so the file and Keychain code sit there.
- The app stays under 100 MB in the background and 200 MB with the window open. 90 days of manual checkups is small. The store loads points on demand (`points(since:)` reads and decrypts only what the page needs), and the size cap protects the case of a later timed checkup.
- Swift only, no new dependencies.
- Real data is off limits while building (CLAUDE.md). The real store and Keychain code are written and compiled, never run by Claude. Real behaviour is checked by the author with the shareable report, and the real-Keychain half of the signing test is the author's to run.
- A stored point carries its own time. Nothing assumes points are evenly spaced, so a timed checkup can feed the same store later.

## Approaches

Decided with the author, one question at a time.

1. **Where the data comes from.** One point per manual checkup now; a timed checkup while the app is open later. The collector is its own design and would be built twice if built here (now designed in [Menu bar and alerts](2026-12-19-menu-bar-and-alerts-design.md)).
2. **What a point holds.** Readings plus the busiest 8 processes (name, start time, owning app, processor, memory, port). Chosen over readings only (no per-process growth) and over findings (no numbers to draw). Allows "this server has held 1.1 GB since Tuesday".
3. **Process identity.** Name plus start time. Chosen over name plus owning app (joins unrelated "node" processes) and over process number plus start time (the number means nothing after a restart, and a second field is not needed).
4. **Retention.** Age limit with a size cap. A summarising step is deferred.
5. **Storage.** One encrypted file (CryptoKit AES-GCM, CryptoKit's random nonce), key in the Keychain, rewritten after each checkup. Chosen over SQLCipher (a third-party dependency in a Swift-only app) and over plain SQLite (breaks "saved history is encrypted"). The format sits behind a protocol, so SQLite can replace it if the timed checkup makes the data large.
6. **Screens.** Graphs on both pages and the Record tab. Rejected: pages only (no place to see or clear what is kept) and tab only (no visible payoff).
7. **Exports.** Rules only, no code. The private/export split shapes where the store lives; the export format would be designed blind and redone for MCP.
8. **Structure.** A new `MacStethoHistory` module with a store protocol, a recorder and a trend reader. `ScanModel` hands each finished checkup to it. Chosen over per-check history (encryption, retention and clearing copied per check) and over writing from `CheckupEngine` (ties the engine to storage and privacy rules).

## Design

### Module and flow

`MacStethoHistory` (new) depends on `MacStethoCore` and `MacStethoSettings`. It holds:

| Part | Job |
|---|---|
| `HistoryPoint` | one checkup: time, schema version, readings, up to the limit of `HistoryProcess` rows |
| `HistoryReading` | check id, metric name (`Metric.name`), value, unit. The key is check id plus metric name, because names repeat across checks |
| `HistoryProcess` | name, start time, owning app name (optional), processor percent (optional), memory bytes (optional), listening port (optional). Name plus start time identifies the process across points |
| `HistoryStoring` (protocol) | `append(point)`, `points(since:)`, `clear()` (also removes set-aside files), `status` (see *The file*) |
| `HistoryRecorder` | turns a finished checkup into one point and appends it, then applies retention |
| `TrendReader` | reads points and answers: the line for a reading, and the two trend findings |

Readings come from `CheckResult.readings`. Process rows come from the transient `ResourceDetails` on the results. `ResourceRow` has no start time today, so `ResourceRow` gains `startedAt: Date?` (filled by `ProcessorCheck` and `MemoryCheck`, which hold it in `ProcessReading`).

`MacStethoSystem` gets `EncryptedHistoryFile: HistoryStoring`, a `KeychainKey` type, and its own file reader and writer. The existing private-file reader caps reads at 1,000,000 bytes and cannot serve a file up to 50 MB. `MacStethoSystem` therefore depends on `MacStethoHistory` for the protocol. A made-up `HistoryStoring` serves tests.

Flow: a checkup finishes, `ScanModel` gives the results to `HistoryRecorder`, the pages and the Record tab ask `TrendReader` for what to draw, and `ScanModel` merges any trend findings into the pages. Checks never import `MacStethoHistory`.

### What a checkup stores

- A **completed checkup** stores one point with every reading that exists. A reading that could not be read, or a check that said "could not check", is left out, so that graph has a gap. Nothing is stored as zero.
- A **stopped checkup** stores nothing.
- A missing optional value on a process row (percent, bytes, port) is stored as missing. A trend never reads missing as 0.
- A point holds whole-Mac readings (processor use, busiest processor share, stuck count, memory used and total, swap, pressure level, disk free and total) and up to 8 busiest processes by memory, then processor.
- **Not stored:** finding text, explanations, paths, command lines, window titles, file contents, user or computer names, and the full process list.

### A deliberate change to an earlier rule

`ResourceDetails` and `CheckResult.details` are documented as "never saved", and the Processor and Memory spec says the full process list must not enter history. This slice narrows that on purpose: a few busy rows are copied into the private, encrypted store. The result itself is still saved without details. The plan includes updating those two code comments and the old spec line to point here, as CONVENTIONS "Docs and history" requires.

### The file

- Lives in the app's own folder under Application Support, with owner-only permissions (0600 file, 0700 folder), asked to be excluded from backups, and marked so Spotlight does not index it. These are requests to macOS, and the screen says so.
- Encrypted with AES-GCM and CryptoKit's random nonce on every write. The header (version) is authenticated, so a changed file fails to open rather than opening wrongly.
- Written to a temporary file in the same folder, flushed to disk, then moved over the old one, so a crash keeps the previous history.
- Key: 256-bit, created on first use, kept in the Keychain as a generic password item for this app, available after first unlock, this device only.

**Three outcomes when the app opens the store:**

| What happened | What the app does |
|---|---|
| The key is available and the file opens | Normal. |
| The Keychain is locked, or access is refused or unavailable right now | Change nothing and record nothing. The Record tab says history is not available right now. The app tries again next time. |
| The key item is missing while a file exists, or the file fails its authentication tag, or its version is newer than the app knows | Set the file aside under a new name, start a new history, and say so on the Record tab, including that the old file was kept. |

The app never creates a second key over a file it has not first set aside. Set-aside files are encrypted with a key that may be lost, so they cannot be read again. At most 3 are set aside. When a fourth history cannot be opened, it is left where it is, nothing is saved, and the Record tab says "Clear history to start again". Nothing is ever deleted by itself: only **Clear history**, after the user confirms, removes the history file and the set-aside files. This is the one place besides the actions module that removes files, and the lint rule `no_deletion_outside_actions` names it (`HistoryFolder+Removal.swift`).

### Retention

After every append: drop points older than the age limit, then, if the file is still over the size cap, drop the oldest points until it fits. If a single point does not fit, history stops saving and the Record tab says so. Each append re-encrypts the whole file, which is acceptable at this size; the timed checkup is the case that may need a different format. Limits (`history` block in the settings file, validated like the other limits; a bad field uses its default and is reported; a block that makes no sense as a whole uses the last working one and is reported):

| Limit | Default | Valid |
|---|---|---|
| keep days | 90 | 1...365 |
| size cap, megabytes | 50 | 1...500 |
| processes per point | 8 | 1...20 |
| minimum points for a graph | 3 | 2...50 |
| minimum days for trend words | 2 | 1...30 |
| look-back days for trend words | 7 | 2...90 |

`HistoryLimits` lives in `MacStethoSettings`, which does not depend on `MacStethoHistory`. The settings changes are: `LastWorking` gains `history`, `AppSettings` and `SettingsLoader` read the `"history"` key, `SettingsProblem` gains `invalidHistoryLimits` with a plain sentence in `Notices`, and the `ScanModel` settings call and its fakes pass the new value.

### Trends

All trend rules look only at points within the look-back days, and treat each point as it is, with no merging of points made close together.

- **Graph:** drawn for a page's main reading (processor: whole-Mac use; memory: used and swap) when there are at least the minimum points. Below that the page keeps its card, now saying how many more points it needs: "I need at least 3 checkups to draw this. I have 1."
- **A reset:** if a reading falls to less than half of the previous point's value, every trend rule starts again from that point. A restart of the Mac zeroes swap and every process's memory, and a series must not span it.
- **Swap trend** (finding `memory.swapTrend`, *needs attention*): within the look-back days and after the latest reset, swap used at the latest point is at least double its value at the earliest point, both at or above 1 GB, with at least 5 points spanning the minimum days. Says "Swap went from 1.4 to 3.1 GB over 3 days."
- **Steady growth** (finding `memory.growth.<name>`, *needs attention*, at most 3): a process, identified by name plus start time, that appears in at least 5 points spanning at least the minimum days, with memory never falling by more than 5% between neighbouring points where it appears, a total rise of at least 20% and at least 200 MB. A point where the process is absent from the top 8 is skipped, not counted as a fall. A restart gives a new start time, so it is a new process. A missing memory value ends the series. Says "Dev server has grown from 400 MB to 1.1 GB over 3 days." It names the process and its owning app. It does not say "idle". No action buttons (Quit is a later slice).
- Wording follows the doctor's rules in CONVENTIONS: first person, short sentences, numbers from measurements.
- Trend findings are **computed, not stored**, so changing a limit changes them at once. They have stable ids, so the ignore list works.
- A trend never contradicts a point-in-time finding. If both fire for one process, the page shows both.

### Pages and Record

- **Processor and Memory pages:** the trends card becomes a graph card. The graph always shows its chart frame. With enough data it draws the line. Below the minimum points the same empty chart shows the message over it: "I need at least 3 checkups to draw this. I have 1." (also at 0).
- **The chart** has values on the left (five labels, top to bottom, such as 8, 6, 4, 2, 0 GB or 100%, 75%, 50%, 25%, 0%, with a grid line at each) and times along the bottom. The number of times follows the width of the chart: about one for every 90 px, so a wider window shows more. `MacStethoScreens` says what each label reads, and `MacStethoUI` says how many fit.
- **Record, history tab:** a list of past checkups (time, one line of numbers), the same chart, and how many days and how much space are kept in the subtitle. The doctor speaks in the right panel, never in the main panel, and **Clear history** is a button in the doctor's bubble. It asks first and says what it deletes ("all saved checkups on this Mac, including any set-aside history files; nothing else"). Its words say what the app does ("encrypted, readable only by you, left out of backups when macOS allows"), never that other programs cannot read it.
- **Keep history** is a switch on the Settings page, General tab (the Preferences page), not on the Record tab. It is a saved screen choice, stored with the other choices (`SavedChoices` and its preference store), not in the settings file, which the app only reads. Turning saving off stops new points. The user chooses separately whether to clear the old ones, on the Record tab.
- Empty, "not available right now", "older history could not be read", "saving stopped (too big)", "paused until cleared" and "cleared" are shown, not hidden. Not-checked-yet and "history off" are different things and are said differently.

### Exports: rules only

No code in this slice. The rules, so later work keeps to them:
- The private store and exports never share a folder. An export goes to a folder the user chooses.
- Exports are cleaned up and not encrypted: approved numbers and categories, and names only where the user ticks them.
- Outside access (MCP, command line) reads exports only, never the private store.
- The app never says exports are protected.

### Key-handling and signing test

The Keychain key outlives a build only if the app's signing identity stays the same. An ad hoc signed build gets a new identity each time, so an old key may be unreadable or ask for a prompt. The test has two parts.

1. **Automated, made-up data:** a fake key provider returns "locked", "refused", "item missing" and "wrong key", and a made-up file fails its tag. The table in *The file* is the expectation: locked or refused changes nothing, the other two set the file aside and start a new one. Nothing is overwritten or lost. This tests the app's handling, not the real Keychain.
2. **By the author, with the real Keychain** (step list goes in the plan): build and sign with the certificate, take a checkup, quit, rebuild with the **same** certificate, take another. **Expected: the history opens and has both points.** Then rebuild ad hoc. The outcome is observed and written into the README: either it opens, or it says it was set aside and starts anew. **The test fails if** the old file is deleted or overwritten, the app crashes, or history is empty with no notice. The recorded outcome decides what the README and release notes say about signing. Claude does not run this.

### Docs and housekeeping

- Update the "never saved" comments in `ResourceDetails.swift` and `Results.swift`, and the old Processor and Memory spec line, to point to this spec.
- `Package.swift`: new targets `MacStethoHistory` and its test target; `MacStethoScreens` and `MacStethoSystem` depend on it; the app target wires `EncryptedHistoryFile`.
- Feature list: the blocked tables lose the rows this slice unblocks.

### Tests

Per conventions, only what a person would notice:
- One test through the recorder and a made-up store: a checkup becomes one point with at most 8 processes, no finding text and no full process list; a stopped checkup stores nothing; a failed check leaves a gap, not a zero.
- Retention: old points drop by age, then by size; one point too big stops saving and says so.
- The trend reader: no graph and no trend words below the minimums; swap trend and steady growth fire and are worded without "idle"; a burst, a dip and a restart do not; the same name with a different start time is a different process.
- The file: round trip; changed file fails; the three outcomes in the table.
- A privacy test: no path or command line in any stored point or trend text.
- One screen test per new state: graph, not enough points, history off, not available now, could not read, saving stopped, cleared.
- The settings fallback test for the `history` block.

## Left to the builder

Binary layout inside the encrypted envelope, Keychain item attributes within the rules above, how the graph is drawn (reusing the mockups' parts), how the recorder orders ties among the busiest processes, and where the recorder and trend reader are registered.

## Calls made without the user (check these)

1. **One point per checkup, no minimum interval, and no merging for trend rules** (the author chose this). Repeated checkups in one afternoon can still count as several points. The 2-day minimum partly covers it, and the risk is accepted.
2. **Defaults** in the limits table: 90 days, 50 MB, 8 processes, 3 points for a graph, 2 days for trend words, 7 look-back days.
3. **Trend rules:** swap doubles from at least 1 GB over 5 points; growth is at least 20% and 200 MB, never dipping more than 5%, over 5 points; a fall to less than half resets the series.
4. **Process identity is name plus start time.** The author said personal data is no concern in the private store and did not pick an option, so this was my pick.
5. **Trend findings are computed from history, not stored,** and merged by `ScanModel`. Checks never read history. They have no action buttons.
6. **A "Keep history" switch (default on), saved with the other screen choices,** and a confirmed **Clear history** that also removes set-aside files.
7. **A locked or refused Keychain changes nothing; a missing key or failed tag sets the file aside,** never deletes it. After 3 set-aside files, the next unreadable one is left alone and history pauses until the user clears it (decided with the author; nothing is deleted without a click).
8. **Key availability:** after first unlock, this device only, so a restored backup on another Mac starts a new history.
9. **File location and flags:** Application Support, owner-only, asked to be left out of backups and search indexes, with "when macOS allows" wording on screen.
10. **A completed checkup stores what it read; a stopped one stores nothing.**
11. **Graphs replace the trends card** only above the minimum points; below it the card says how many more are needed.
12. **The real-Keychain half of the signing test is the author's to run;** its outcome sets what the docs say about signing.
13. **Set-aside files and a trend never contradicting a point-in-time finding** are new rules this doc adds.
