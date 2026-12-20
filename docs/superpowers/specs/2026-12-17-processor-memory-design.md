---
role: spec
created: 2026-12-17
last_updated: 2026-12-20
status: approved
---

# Processor and Memory: point-in-time checks and pages

First slice of [Group B: Live health](2026-12-14-feature-list.md). It adds the second and third checks beside disk space, and fills the Processor and Memory pages. Everything that needs stored readings waits for History.

## Intent

The first Mac is an M1 with 8 GB of memory. What wastes processor time and memory there is the chore the app exists to remove. This slice answers "what is using my Mac right now, and is something wrong?" with one checkup, in plain words, with the owning app named for every helper.

It also unblocks, later: app names in the shareable report (the first check to collect app names) and specialist checkups (the first area with more than one check).

## Goals

- `ProcessorCheck`: processor use sampled several times in one checkup, so a short burst is not a problem. It finds **stuck** processes (high in every sample) and **leftover** ones (their app has closed). It names the app that owns each helper.
- `MemoryCheck`: memory pressure, current swap, and **forgotten development servers**.
- A Processor page and a Memory page: live list of what uses the most, a detail panel for the one picked, the doctor's advice.
- Findings, readings and report lines from both checks, like disk space.
- Made-up data only. The real readers are written, never run by the author.

## Non-goals

- Anything over time: processor use over time, swap trend, steady growth, "high for 40 minutes", "idle", "still growing". These wait on **History** (Group B, built next). **Update:** History is now built, see the [History design](2026-12-18-history-design.md). It adds the graphs, the swap trend and steady growth. "High for 40 minutes", "idle" and "still growing" stay out.
- Quit and force quit, and any button that implies them. They come as their own slice, with their own confirmation, after the shared treatment flow is agreed.
- Ports in use (Good), pausing apps (Low), the Processes page, the menu bar. **Update:** the Processes page and ports in use are designed and built in the [Processes design](2026-12-19-processes-design.md). The menu bar is built ([Menu bar and alerts](2026-12-19-menu-bar-and-alerts-design.md)). Pausing apps stays out.
- The "app names" checkbox in the shareable report. This slice only makes the names available.

## Anti-goals

- Saying "idle", "growing" or "high for N minutes" without a measurement behind it. A single reading proves less, so the app says less.
- Reading a path, a command line or a file. Only the process's executable name and its owning app's name are read.
- A checkup that cannot be stopped while it samples.

## Constraints

- [CONVENTIONS.md](../../../CONVENTIONS.md) applies: each check is its own module; reads go through a protocol; one broken check does not stop the others; messages hold no path.
- The app stays under 100 MB in the background and 200 MB with the window open. Keep only the busiest processes (a few dozen), not all of them.
- Memory counts 1 GB as 1,073,741,824 bytes.
- Real data is off limits while building (CLAUDE.md). Real behaviour is checked from a shareable report the user sends.

## Approaches

1. **One check per area (chosen by the user).** `ProcessorCheck` and `MemoryCheck`, each with its own reader protocol. The real readers share a small process-listing helper in `MacStethoSystem`. Independent failures, matches the module rule.
2. One shared "process snapshot" reader for both. Cheapest to run, but one failed read breaks both checks. Rejected.
3. One combined "Performance" check. Least code, but specialist checkups for a single area become awkward. Rejected.

Also decided by the user: point-in-time only (history parts wait), and checks **plus both pages**, without graph, growth or Quit buttons.

## Design

### Facts and readers

Readers live in `MacStethoCore` as protocols, like `DiskSpaceReading`. Real ones live in `MacStethoSystem`.

| Reader | Gives |
|---|---|
| `ProcessSampling` | several samples a short time apart. Each sample is a list of processes: identity, executable name, owning app (or none), start time, processor share in that sample, total processor time used so far, whether it is part of macOS, listening ports. |
| `MemoryReading` | total and used memory, pressure level (normal, warning, critical), swap used and total, and per process memory for the busiest. |

A reader that is refused or cannot answer throws `ReadError`, so the check says "could not check" with a fixed reason. Sampling looks at cancellation between samples, so Stop is heard at once.

### ProcessorCheck

- **Stuck**: above the high limit in **every** sample. Total processor time over time since start gives a lifetime average, which the detail panel may show as "about N% since it started". This is a single-reading fact, not history.
- **Leftover**: a helper whose owning app is no longer running and which still uses more than a low floor.
- **Levels**: stuck or leftover alone is *needs attention*. Both together is *serious*.
- **Explanation** says what it is, why it matters (battery, heat), and what can be done by hand. There is no Quit action in this slice, so findings carry no actions.
- **System processes** are marked as part of macOS and are explained, never flagged as leftover.
- **Finding id** is stable across checkups (keyed on the owning app's or process's name, never the process number), so it can be ignored.
- **Readings**: whole-Mac processor use, busiest process share. **Report lines**: numbers only, such as "Processor: busiest process 23%, 0 stuck".

### MemoryCheck

- **Pressure**: warning is *needs attention*, critical is *serious*.
- **Swap**: used above a limit is *needs attention*, above a higher limit *serious*.
- **Forgotten development server**: a process that is not part of macOS, is listening on a port, runs a known development runtime (node, python, ruby, php, deno, bun, java), has run for at least a limit of days, and holds at least a limit of memory. The text says "running for 3 days, holding 1.1 GB, port 3000". It never says "idle" or "growing". It adds: "Nothing here shows whether anything uses it."
- **Readings**: used, total, swap, pressure. **Report lines**: numbers and the pressure word only.

### Settings

All limits go in the settings file, like disk space, each with a default and a check that they make sense. A bad field falls back to its default and is reported. A block that is not an object, or whose fields make no sense as a whole, falls back to the last working limits and is reported. Defaults are the author's to tune from the first shareable report:

| Limit | Default (proposal) |
|---|---|
| processor "high" | 90% of one core in every sample |
| samples and spacing | 5 samples, 1 second apart |
| leftover floor | 10% |
| swap needs attention / serious | 2 GB / 4 GB |
| dev server: days, memory floor | 1 day, 200 MB |
| dev runtimes | the list above |

### Results

`CheckResult` must not carry the full process list into storage. The page needs that list, so it travels the way `report` already does: a transient value on the result that is **never written out or read back**. (History, built after this slice, does not save the list either. It copies the busiest few rows into its own encrypted store: see the [History design](2026-12-18-history-design.md).) **Decided by the user:** findings are local and may hold the owning app's or process's name and other details, such as numbers, ports, run time and the pressure level. They never hold personal data: no path, command line, user or computer name, window title or file content. The shareable report carries no names until the names checkbox is built.

The wider idea behind this decision is not part of this slice: local data stays private, and only a separate, cleaned-up export is shareable. See *Parked* below.

`MetricUnit` gets any extra unit the readings need (for example a count).

### Pages

Built in `MacStethoScreens` (content) and `MacStethoUI` (drawing). The data is the last checkup's. Pages do not poll. "Updated just now" becomes the time of the checkup.

| Page state | What it shows |
|---|---|
| Not checked yet | the doctor, a title, one sentence, a "Check now" button |
| Checking | the usual progress |
| Calm | title "Processor: calm at 23%", list of busiest apps with bars, advice bubble "All quiet" |
| Something stuck | title "Processor: one thing stuck", the offender at the top in the warning tone |
| App picked | detail panel: what it is, belongs to, running since, processor now and average since start, why it matters. **No** Quit buttons. |
| Part of macOS picked | same panel, saying it is part of macOS |
| Could not check | one reason from the fixed set, whether anything was changed (nothing), and a retry |

Memory mirrors it: title "Memory: swapping heavily" or "Memory: 6.3 of 8 GB used", a list by memory, and a panel for the forgotten-server finding with port and run time. In place of the graph both pages show one card: "Trends need a few days of notes. Until then I show what is happening now." Memory has no Quit or "Quitting" tab in this slice.

### Mockups

Settled first, per conventions. Edit [processor.js](../../design/mockups/js/pages/processor.js) and [memory.js](../../design/mockups/js/pages/memory.js) to add views for the states above. The existing history and Quit views stay: they are the later design. Mark them "later" in their notes. All styling comes from the shared CSS and parts in `js/components/`. Show the unhappy states too: not checked yet, could not check.

### Docs

- Add a "Blocked in Group B" table to the [feature list](2026-12-14-feature-list.md): processor use over time, swap trend, steady growth (wait on History); quit and force quit (wait on the treatment flow).
- When the slice is done, the Group A blocked rows "App names by checkbox in the report" and "Specialist checkups" become ready (separate tasks).

### Tests

Per conventions, only what a person would notice:
- One test per check through the engine with made-up readers: a stuck helper is named with its owner, a leftover is flagged, a burst in one sample is not, a pressure or swap case, a forgotten server is described without the words "idle" or "growing", a refused read gives "could not check".
- One screen test per page state above, drawn with `Scrolling`-safe content.
- A privacy test: no path or command line appears in any result or report line.

## Parked

**Private local data and a shareable export, kept apart.** Decided by the user:
- Local findings and history are private, **on every user's Mac, not only the author's**. AI tools and other apps should not be able to read them.
- Exports go to a separate folder. They are **cleaned up, not encrypted**: approved numbers and categories, names only where the user ticks them. They are plain files that AI tools and other people may read.

It touches storage, history, the report and Outside access (MCP, Later), so it is its own design, placed in the [feature list](2026-12-14-feature-list.md). Notes for it:
- The realistic protection is layered: a private folder with owner-only permissions, encryption at rest with a key held in the Keychain for this app, and left out of backups and search indexes. macOS cannot fully stop another program that runs as the same user, so **the app must never claim that AI cannot read the data**. It says what it does (encrypted, owner-only), as the conventions require.
- A sandboxed container would protect more, but a sandboxed app cannot read other processes, which Processor and Memory need. That trade-off belongs in the storage design.
- Any outside access (MCP) reads only the cleaned-up exports, never the local data.

This slice only keeps to the rule it implies: nothing personal in a finding, and the full process list never saved.

## Left to the builder

Exact system calls for each reader, the process-listing helper, how the owning app is found, how many processes are kept, sample timing within the limits above, the exact wording of each finding, and where the two checks are registered.

## Calls made without the user (check these)

1. Single-reading wording replaces the mockups' "40 minutes" and "idle for 3 days".
2. Levels: stuck or leftover = needs attention, both = serious.
3. Dev server means a listening, non-macOS process of a known runtime; the runtime list is configurable.
4. Defaults in the table above.
5. Process list rides on the result as a transient value, like `report`.
6. Pages show the last checkup's data and do not poll.
7. Report gets numbers only. The names checkbox is a later task.
8. Finding ids are keyed on app or process name.
9. "No personal data" in a finding means: no path, command line, user or computer name, window title or file content (the user said "except PII"; this list is mine).
