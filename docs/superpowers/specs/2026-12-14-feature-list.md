---
role: spec
created: 2026-12-14
last_updated: 2026-12-22
status: approved
---

# MacStetho features by group

Every feature of the [design doc](2026-12-13-macstetho-design.md), split by priority. A group is planned in depth, with its screens and scenarios, then built. Before a group starts, pick its must-haves and anything else it needs.

Priorities: **Must** and **Good** are for the first public release, **Low** may slip to the next one, **Later** comes after. An item marked \* was not ranked in the design doc; its place is a proposal.

## Group A: Foundation

| Feature | Must | Good | Low | Later |
|---|---|---|---|---|
| App shell and home | window and side rail; every page present, unbuilt ones saying "not built yet"; home picture of the Mac\*; doctor and six moods\*; missing-permission offer\* | mood preference\*; grey menu bar icon\* | | |
| Checkup and findings | module structure; full checkup; explanation and risk level per finding; "could not check" | specialist checkups | scheduled checkup | |
| Treatment and safety | preview; confirmation by risk level; Trash or delete; bulk choice without Risky; unrecognised never Safe; activity log | restore from Trash and cleanup history | administrator rights setting | |
| Ignore list and limits | ignore a finding; add a file, folder or app; limits in a settings file; no cleanup if the list cannot be read | | | |
| Privacy and settings | nothing about the user sent anywhere; encrypted history; list of internet uses with switches; folders the user adds; local data kept private from other apps and AI tools, with cleaned-up exports in a separate folder\* | | | search the whole home folder |
| Shareable report | approved fields only; preview and copy; app names by checkbox | | full report | |

### Blocked in Group A

An item is ready again when the task it waits on is built. The first cleanup, [Developer leftovers](2026-12-22-developer-leftovers-design.md), is built, and with it the treatment flow: preview, confirmation by risk level, Trash or delete, bulk choice without Risky, unrecognised never Safe, the encrypted activity log, and no cleanup if the ignore list cannot be read. The mood preference, also in Group A, was not blocked and is built. The grey menu bar icon waited on the menu bar item, which is built, so it is built too.

| Item | Waits on | Group |
|---|---|---|
| App names by checkbox in the report | The checkbox task itself. The app owning each helper is read now (built with [Processes](2026-12-19-processes-design.md)) | B |
| Exports in a separate folder | A consumer of exports (the full report, or outside access). The rules are written in the [History design](2026-12-18-history-design.md); the code waits | B |
| Scheduled checkup | A schedule and a full checkup that runs unattended. The background collector it waited on is built ([Menu bar and alerts](2026-12-19-menu-bar-and-alerts-design.md)) and takes only light readings | B |
| Specialist checkups | Processor and Memory: more than one check to choose from | B |
| Restore from Trash and cleanup history | its own slice. The activity log it needs is built ([Developer leftovers](2026-12-22-developer-leftovers-design.md)) | C |
| Add a file or folder to the ignore list | Disk map and files: the file scanner | C |
| Add an app to the ignore list | Apps: the list of apps | C |
| Folders the user adds | Disk map and files: the file scanner | C |
| Search the whole home folder | Disk map and files: the file scanner | C |
| Full report | Disk map and files: the file scanner, which supplies the names | C |
| Administrator rights setting | Apps: uninstall with leftovers (or Group B startup items, system-wide) | C |
| List of internet uses with switches | Updates and distribution: self-update | E |

## Group B: Live health

| Feature | Must | Good | Low | Later |
|---|---|---|---|---|
| Processor | use over time; app owning each helper; stuck and leftover processes\*; quit and force quit | ports in use | pausing apps | |
| Memory | pressure; swap trend; steady growth\*; forgotten development servers\* | | | |
| Network | use per app; trends (built, [Network](2026-12-20-network-design.md)) | current connections per app\* (built) | | |
| Battery and sensors | health; drain per app; Bluetooth device battery; what blocks sleep\* (built, [Battery](2026-12-20-battery-design.md)) | charge limit and two-limiter warning\* (built) | temperatures | |
| Startup and background | list, owning app, switch off | alert for a new item | | |
| Processes | own page: running processes, what started each, use now and over time, open ports, plain explanation for known ones | | | |
| History | history and trends | | | |
| Menu bar and alerts | menu bar item and panel; background collector | alerts as notifications | | own alert sound |
| Other health checks | | graphics use; disk health; security health; backup status; crashing apps; permissions review | maintenance tasks | |

### Blocked in Group B

The first slice, [Processor and Memory](2026-12-17-processor-memory-design.md), is point in time. [History](2026-12-18-history-design.md) is built and adds processor use over time, the swap trend and steady growth. [Menu bar and alerts](2026-12-19-menu-bar-and-alerts-design.md) is built: the menu bar item and panel, the background collector, and alerts for a full disk and a stuck app. [Processes](2026-12-19-processes-design.md) is built: the Processes page with its By app, All and Ports views, and with it the Processor Good item "ports in use". [Startup](2026-12-20-startup-design.md) is built: the list, the owning app and memory, and a real switch for the user's own launch agents, with instructions for the rest. [New startup-item alert](2026-12-20-startup-alert-design.md) is built: a background read, a saved list of items seen switched on, and one notification per newly switched-on item. [Battery](2026-12-20-battery-design.md) is built: health, drain per app now, Bluetooth device battery, what blocks sleep, charge limit and the two-limiter warning. [Network](2026-12-20-network-design.md) is built: live rates, today's bytes per app, traffic history, leftover-download findings and current connections as numeric addresses; its real readers are compiled but have not yet been run on a real Mac. An item is ready again when the task it waits on is built.

| Item | Waits on | Group |
|---|---|---|
| Processor and Memory: quit and force quit | its own slice. The treatment flow it needs is built ([Developer leftovers](2026-12-22-developer-leftovers-design.md)) | C |
| Alert that an update is ready | Updates and distribution: self-update | E |
| Mute for today on a disk alert | Disk: a page to mute it from. The Settings switch still silences the whole kind | C |

## Group C: Disk and apps

| Feature | Must | Good | Low | Later |
|---|---|---|---|---|
| Disk map and files | map and explorer; large and old files; installer files; what grew; System Data breakdown; phone backups and old iOS updates | duplicates; hidden snapshots; synced cloud space; move to external drive | similar photos; empty folders and broken links; Messages attachments | similar videos and music |
| Developer leftovers | Xcode, npm, pnpm and other caches; project build folders; local AI models | projects untouched for months\* | | |
| Apps | uninstall with leftovers; unused apps | leftovers of removed apps; extensions and plugins; Intel app warnings | | app update checks; cleanup when an app is moved to Trash |

### Built in Group C

[Developer leftovers](2026-12-22-developer-leftovers-design.md) is built: Xcode, npm, pnpm and other caches, and project build folders found in the project folders list, with the treatment flow. Still open in that row: local AI models, and "projects untouched for months". The project folders list in Settings is a stand-in for the file scanner, which replaces it when Disk map and files is built.

## Group D: App details

| Feature | Must | Good | Low | Later |
|---|---|---|---|---|
| Brave | tabs, duplicates, closing tabs, extensions, cache, memory | | extension for idle time and sleeping tabs | |
| VS Code | windows, memory, extensions | | | |
| Docker | images, containers, volumes, disk use | | | |
| Safari, Mail, Music | | Mail | Safari | Music |

## Group E: Release

| Feature | Must | Good | Low | Later |
|---|---|---|---|---|
| Updates and distribution | self-update; website; releases; trademark search\* | | | |
| About | app tab; developer tab, including its open headline and middle block | | | |
| Outside access | | | | agent access over MCP; command-line version |

## Order

A, B, C, D, E follows the design doc's build order. Group A is planned first. Its one real check is disk space.

Once a group is completely done, its specs, plans and other working documents move to an `archived` subdirectory of the folder they are in. This list stays where it is.
