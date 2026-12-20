---
role: spec
created: 2026-12-19
last_updated: 2026-12-20
status: approved
---

# Processes: the page for every running process

A slice of [Group B: Live health](2026-12-14-feature-list.md). It adds the Processes page: every running process, who owns it, who started it, what it listens on, and a plain explanation for the ones the app knows.

## Intent

Processor and Memory answer "what is using the Mac right now". They show the busiest few dozen processes and judge them. They cannot answer "what is this quiet thing I do not recognise, who started it, and is it safe". Network and Battery will ask the same question later ("which app is this connection from", "what is draining"). One page answers it once.

The owning app of each process is already read (see the [Processor and Memory design](2026-12-17-processor-memory-design.md)). This slice reads more fields for more processes and shows them.

## Goals

- A **Processes** page in the side rail, beside Processor and Memory, with three views over the same list:
  - **By app**: processes grouped under their owning app, helpers nested.
  - **All**: every process, with search and sorting by name, processor, memory or start time.
  - **Ports**: every process that listens on a port, by port.
- A detail panel for the picked process: what it is, belongs to, started by, running since, processor and memory now, ports, and why it matters.
- A **plain explanation for known processes**, from a fixed list kept in the code.
- Links from Processor and Memory: "Open in Processes" on a picked process, and the forgotten-server finding opens the Ports view.
- Made-up data only. The real reader is written, never run by the author.

## Non-goals

- Quit, force quit and pause. They wait on the treatment flow ([feature list](2026-12-14-feature-list.md), Blocked in Group B). The page has no such button and no text that implies one.
- Findings, judgements and alerts. Processor and Memory judge; this page informs. It adds nothing to the checkup, the report or the history.
- Use over time for every process. History keeps only the busiest few per point. The panel shows a history line for a process that has one, and says nothing for one that has none.
- Network connections per app (its own slice), and "ports in use" as a Processor Good item (this slice's Ports view covers it; the feature list row is updated at the end).
- The names checkbox in the shareable report.

## Anti-goals

- Guessing what an unknown process is. An unknown process gets its facts and the line "I do not know this one." Never a guess presented as a fact.
- Reading a path, a command line, an environment, a window title or a file. Only the executable name, the owning app's name and the starter's executable name are read.
- Saving the list. It lives in memory while the page is open and is dropped when the page closes.
- Making the app heavy on an 8 GB Mac for the sake of a long list.

## Constraints

- [CONVENTIONS.md](../../../CONVENTIONS.md) applies: the check-style split (reader protocol in `MacStethoCore`, real reader in `MacStethoSystem`), content in `MacStethoScreens`, drawing in `MacStethoUI`, every page in the rail from the start, mockups settled first with unhappy states, no path in any message.
- The app stays under 100 MB in the background and 200 MB with the window open. The page reads on open and on Refresh only. It does not poll.
- Real data is off limits while building (CLAUDE.md). Real behaviour is checked from a shareable report the user sends.

## Approaches

1. **Processes owns the full inventory; Processor and Memory link into it (chosen by the user).** One new page, three views, one new reader. The other pages keep their busiest-first lists and findings.
2. Ports on the Processor page, the rest on Processes. Matches the design doc's wording, but ports describe a process, not processor use, so they would be sought in two places. Rejected.
3. Fold Processor and Memory into Processes as sort modes. Shortest rail, but it removes the area advice the design doc keeps and reworks built pages. Rejected.

## Design

### Reader

A new protocol in `MacStethoCore`, separate from `ProcessSampling` so the checkup stays as it is:

| Reader | Gives |
|---|---|
| `ProcessInventory` | every process the Mac lets the app see, from two readings a short time apart: identity, executable name, owning app (as `OwnerApp`), whether part of macOS, **starter** (see below), start time, processor share, memory held, listening ports, and the total number of processes found. |

`ProcessInventory` throws `ReadError` with a fixed reason, like the other readers, so the page can say "could not check".

**Starter** is the process that launched it: `launchd` (started with the Mac or the login), another app, or a terminal. It is the executable name of the parent process only, as an enum: `.launchd`, `.process(name)`, `.unknown`. It is a fact about the parent, not a claim about why the user ran it.

The real reader lives in `MacStethoSystem`, next to `ProcessListing`, and reuses its owner logic. Processes of other users and ones the app is refused are listed with what could be read; unreadable fields are `nil` and shown as "not shown", never as zero.

### Limits

All in the settings file with a default and a sense check, like the others. A bad field falls back to its default and is reported.

| Limit | Default (proposal) |
|---|---|
| most rows listed | 1,000. If more exist the page says "Showing the 1,000 busiest of 1,340." |
| gap between the two readings | 1 second |

### Known-process explanations

A table in code, keyed on executable name: a short "what it is", "why it matters" (heat, battery, memory) and whether it is part of macOS. Written in the doctor's plain words. Only names the author has checked go in. A known name whose owner or system flag disagrees with the table (for example a process called like a system one that is not part of macOS) shows the facts and no explanation. That keeps a lookalike from borrowing a trusted description.

### Views

All three share one list and one picked process, so switching view keeps the pick.

| View | Rows | Sort |
|---|---|---|
| By app | app name, helper count, processor and memory summed over its helpers, expand to the helpers. Processes with no app are under "Not part of an app". macOS processes are under "macOS". | memory, biggest first; changeable |
| All | one row per process: name, owner, processor, memory, running since | name by default; changeable; search by name or owner |
| Ports | one row per listening port: port, process, owner, running since | port number |

Summed values are the sum of what was read, and say "at least" if some members could not be read.

### Detail panel

| Part | Content |
|---|---|
| Title | the process name and, if known, its one-line description |
| What it is | the known explanation, or "I do not know this one." followed by the facts |
| Belongs to | the owning app, or "no app", or "I could not tell" |
| Started by | `launchd`, the starter's name, or "I could not tell" |
| Running since | a relative time and a date |
| Now | processor and memory, from the two readings |
| Ports | the ports it listens on, or "none" |
| Why it matters | known explanation only |
| History | the process's line from History, only when it has one |
| Open in | none in this slice |

No Quit button. Where the owning app is closed and the process still uses more than the Processor floor, the panel says it "looks left behind" **only if** the last checkup flagged it as a leftover; the page does not make that call itself.

### Page states

| State | What it shows |
|---|---|
| Not read yet | the doctor, a title, one sentence, a "Read the list" button |
| Reading | the usual progress |
| Ready | the view tabs, the list, the doctor's one-line summary ("312 processes, 41 belong to apps, 6 listen on a port") |
| Search finds nothing | the doctor and "Nothing matches that." |
| Nothing listens (Ports) | the doctor and one sentence |
| Part of the list is hidden | a note: "Some processes are not shown to apps like me" and, if over the limit, the cap note |
| Could not check | one reason from the fixed set, "nothing was changed", and a retry |

The page reads when opened and on Refresh. "Updated just now" shows the time of the reading.

### Links from Processor and Memory

- A picked process on either page gets a text button "Show in Processes". It opens Processes, All view, with that process picked. If the process has gone, the Processes page says "That one has stopped."
- The forgotten-server finding gets "Show ports", opening the Ports view.
- The side rail gets a **Processes** entry in the group with Processor and Memory. Until built it says "Not built yet"; the entry is added with this slice, so that line is only seen while building.

### Privacy and results

- No new result type goes into `CheckResult`, history or the report. The list is a transient value held by the page's model.
- Messages hold no path or command line. Process and app names are local data and may be shown on screen, as on the Processor page.
- Nothing from this page enters the shareable report.

### Mockups

Settled first, per conventions. Add `processes.js` to [the mockups' pages](../../design/mockups/js/pages/) and a rail entry. Views: By app, All, Ports, picked known process, picked unknown process, search with no match, nothing listening, partial list, not read yet, could not check. Edit [processor.js](../../design/mockups/js/pages/processor.js) and [memory.js](../../design/mockups/js/pages/memory.js) to add the "Show in Processes" and "Show ports" buttons. All styling comes from the shared CSS and `js/components/`.

### Docs

- Feature list: in Group B, "Processes" and the Processor Good item "ports in use" are marked built; the Group A blocked row "App names by checkbox in the report" no longer waits on "app owning each helper" (it waits only on the checkbox task).
- Processor and Memory design: at the Non-goals line "Ports in use (Good) ... the Processes page", note that this slice covers them.

### Tests

Per conventions, only what a person would notice:
- One test through the model with made-up inventory: By app groups helpers under their owner, All searches by owner, Ports lists a dev server, and the pick survives a view switch.
- A lookalike test: a process named like a known system one that is not part of macOS gets no explanation.
- A privacy test: no path or command line in any text the page produces.
- One screen test per page state above, drawn with `Scrolling`-safe content.

## Left to the builder

System calls for parent process, start time and ports; the owner logic shared with `ProcessListing`; how the two readings give a processor share; the explanation table's wording and first entries; list drawing for a long list; exact words of each message; where the reader is registered.

## Calls made without the user (check these)

1. Processes is its own rail entry, in the group with Processor and Memory.
2. Starter means the parent process's executable name only (`launchd`, another process, or unknown).
3. The page reads on open and on Refresh, with two readings 1 second apart. It does not poll.
4. List cap of 1,000 rows, set in the settings file.
5. Known-process explanations come from a fixed table in code. A name that disagrees with the table's owner or macOS flag gets no explanation.
6. The panel says "looks left behind" only when the last checkup flagged the process as a leftover. The page makes no judgement of its own.
7. Nothing from this page goes to history, findings, alerts or the report.
8. A missing value is "not shown", never zero.
9. "Show in Processes" is added to Processor and Memory as text buttons, with no Quit beside them.
