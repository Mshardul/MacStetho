---
role: spec
created: 2026-12-14
last_updated: 2026-12-14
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
| Privacy and settings | nothing about the user sent anywhere; encrypted history; list of internet uses with switches; folders the user adds | | | search the whole home folder |
| Shareable report | approved fields only; preview and copy; app names by checkbox | | full report | |

## Group B: Live health

| Feature | Must | Good | Low | Later |
|---|---|---|---|---|
| Processor | use over time; app owning each helper; stuck and leftover processes\*; quit and force quit | ports in use | pausing apps | |
| Memory | pressure; swap trend; steady growth\*; forgotten development servers\* | | | |
| Network | use per app; trends | current connections per app\* | | |
| Battery and sensors | health; drain per app; Bluetooth device battery; what blocks sleep\* | charge limit and two-limiter warning\* | temperatures | |
| Startup and background | list, owning app, switch off | alert for a new item | | |
| Processes | own page: running processes, what started each, use now and over time, open ports, plain explanation for known ones | | | |
| History | history and trends | | | |
| Menu bar and alerts | menu bar item and panel; background collector | alerts as notifications | | own alert sound |
| Other health checks | | graphics use; disk health; security health; backup status; crashing apps; permissions review | maintenance tasks | |

## Group C: Disk and apps

| Feature | Must | Good | Low | Later |
|---|---|---|---|---|
| Disk map and files | map and explorer; large and old files; installer files; what grew; System Data breakdown; phone backups and old iOS updates | duplicates; hidden snapshots; synced cloud space; move to external drive | similar photos; empty folders and broken links; Messages attachments | similar videos and music |
| Developer leftovers | Xcode, npm, pnpm and other caches; project build folders; local AI models | projects untouched for months\* | | |
| Apps | uninstall with leftovers; unused apps | leftovers of removed apps; extensions and plugins; Intel app warnings | | app update checks; cleanup when an app is moved to Trash |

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
