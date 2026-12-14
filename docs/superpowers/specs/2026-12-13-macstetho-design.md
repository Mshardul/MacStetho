---
role: spec
created: 2026-12-13
last_updated: 2026-12-14
status: approved
---

# MacStetho design

A free, open-source Mac app that shows what is slowing or filling your Mac, how risky each fix is, and lets you decide.

Approved on 2026-12-13 as the design so far. Each feature is designed in more depth when it is planned, and its mockups gain more screens and scenarios then.

## 1. Why

Finding what wastes processor time, memory and disk space on a Mac is a repeated chore. MacStetho makes it a checkup that can be run at any time, explains what it finds, and grows with new apps and features.

The first Mac it serves is an M1 with 8 GB of memory and a nearly full disk, so the app itself must stay light.

**Audience:** the author first, then friends and colleagues, then the public.

## 2. Goals and limits

### Goals

- Show in depth what uses processor, memory, network, battery and storage, system-wide and per app.
- Explain every finding and recommend an action. The user decides.
- Show how risky each action is before it runs.
- Keep private data on the Mac.
- Make a new app or check easy to add.

### Scope

Everything that Mac cleaners, system monitors, disk mappers and uninstallers do. General utilities, such as window managers, clipboard history and menu bar hiders, are outside it.
### Not included

- Malware scanning.
- "Free up RAM" buttons, fan control, network blocking.
- Its own battery charge limiter.
- Cleaning inside cloud accounts.
- Automatic cleanup. Nothing is deleted, quit or paused without a click.
- Secure delete, removing app languages or Intel code, and checking for corrupted files.
- Resetting an app to its first-run state.
- A launchd editor, a Homebrew package manager, Finder and Dock settings, camera, microphone and keylogger alerts, weather and clocks, and disk speed tests.

### It has failed if

- A private name reaches the shareable report.
- An action loses data the user was not warned about.
- A guess is presented as a fact.
- The app is noticeably heavy on an 8 GB Mac.

## 3. Approaches considered

| Approach | Trade-off | Outcome |
|---|---|---|
| Use an existing tool | Nothing to build, but no control over depth, privacy or growth | Rejected |
| Python with a local web page | Quick to build, but permissions attach to Python or a launcher and a local server must be protected | Chosen first, then replaced |
| Native Mac app in Swift | More work, but cleaner permissions, menu bar, background collection and no local server | **Chosen** |

## 4. The app

A native Swift app for the current macOS version, with a menu bar item and a background collector that can be turned off. It is written in Swift only; a test against Rust showed no difference in speed or memory when the file scanner keeps only folders and large files, so the scanner keeps as little per file as it can. The interface uses SwiftUI, with AppKit or custom drawing where SwiftUI is too slow, such as very long file lists and the disk map. The app's own use has limits, so that being light on an 8 GB Mac can be tested:

| | Limit | Goal |
|---|---|---|
| Memory in the background | under 100 MB | under 50 MB |
| Processor in the background, on average | under 1% | under 0.5% |
| Memory with the window open | under 200 MB | under 150 MB |

### Scans

- One full checkup.
- Specialist checkups for one area or one app.

Processor use is sampled several times per scan, so a short burst is not reported as a problem. History is kept so trends are visible.

### Code requirements

- Highly modular.
- Highly configurable.
- Ready for terminal commands: everything the app can do is available without the interface, so a command-line version can be added without reworking it.

### Modules

Each check is a self-contained module with four parts:

| Part | Purpose |
|---|---|
| Collect | read the facts |
| Judge | decide what is worth mentioning |
| Explain | why it matters and how safe the action is |
| Act | carry out the action after the user confirms |

The screen, both reports, history and any later agent access read the same results. If a module fails (permission refused, app not running), it reports "could not check" and the others continue.

### System areas

| Area | Includes |
|---|---|
| Processor | use over time, which app owns each helper, stuck or leftover processes, quitting or force quitting a process from a finding, which process holds which port |
| Memory | pressure, swap trend, steady growth, forgotten development servers |
| Network | use per app, trends, current connections per app shown as addresses, with no internet lookups |
| Battery and sensors | health, what is blocking sleep, current charge limit, warning if two charge limiters are active, temperatures, which apps use the most energy over time |
| Other hardware | graphics use (whole system), disk health, Bluetooth device battery |
| Storage | disk map and explorer, large and old files, installer files, duplicates, similar photos, videos and music, empty folders and broken links, hidden system snapshots, space used by synced cloud folders, phone backups and old iOS update files (backups are Risky), what grew since the last checkup, moving large files to an external drive (the copy is verified before the original is removed), size of Messages attachments (cleanup goes through Messages), a breakdown of what macOS calls System Data, saying which parts cannot be seen or removed |
| Developer leftovers | Xcode, Docker, npm, pnpm, other caches, project build folders, projects untouched for months, downloaded local AI models |
| Apps | unused apps, uninstall with leftovers, leftovers of apps already removed, extensions and plugins, Intel apps running through Rosetta, leftover cleanup when an app is moved to Trash |
| System health | how long since the last Time Machine backup or whether one was set up, apps that keep crashing (raw crash reports stay on screen and in the full report) |
| Permissions | which apps can use camera, microphone, screen and disk (view only) |
| Startup and background | what starts at login or runs in the background, which app it belongs to, switching it off, alert when something new is added |
| Scheduled checkup | a weekly checkup that reports what changed |
| Security health | suspicious startup items, unsigned apps, whether macOS protections are on |
| Maintenance | only tasks with a clear reason, each explained |

Temperature sensors rely on undocumented Apple interfaces and may break after a macOS update.

### Detailed app modules

| App | Detail | Known limit |
|---|---|---|
| Brave, without an extension | tabs, duplicates, closing tabs, extensions and their size, cache, total memory | needs the user's permission to control Brave; no reliable memory use per tab |
| Brave extension, in this repository | idle time per tab, sleeping tabs | installed separately |
| VS Code | windows, memory, extensions and their size on disk | no reliable memory or network use per extension |
| Docker | images, containers, volumes, disk use | details need Docker running |
| Safari | storage, memory, open tabs | no idle time without a Safari extension, which is not included |
| Mail, Music | library and attachment size, cache | cleanup goes through the app itself, to avoid damaging its library |

Other apps, including VLC, get the general checks.

### Folders searched

Downloads, Desktop, Trash and code folders, plus folders the user adds. A setting to search the whole home folder comes later.

Duplicate and similar-photo detection never looks inside the Photos library. The disk map still shows its total size.

## 5. Actions and safety

Each action shows its risk level. Items can be chosen one at a time or in bulk.

| Level | Meaning | Protection |
|---|---|---|
| Safe | rebuilds by itself | one confirmation |
| Careful | recoverable, but costs time or settings | states what will be lost |
| Risky | may be gone for good | chosen one by one, second confirmation |

Rules:

- Every deletion is previewed first.
- The user's own files go to the Trash. Caches that rebuild themselves are deleted outright after confirmation.
- Bulk selection never includes Risky items.
- Anything the app does not recognise is never marked Safe.
- If the protected or ignored list cannot be read, cleanup does not run.
- Every action is written to an activity log. It shows the space freed over time and restores items that are still in the Trash.
- Quitting or force quitting is Careful: unsaved work may be lost. System processes cannot be quit.
- Switching off a startup item asks for confirmation only when the switch is flipped from the list, before the item's detail panel has been seen. The panel states what is lost, so switching off from there acts at once. Switching back on never asks.
- Apps with their own screen (Brave, VS Code, Docker) are opened by clicking them in the app list, and each has a button back to the list.
- Any finding can be ignored. The user can also add a file, folder or app to the ignore list in Settings. Limits such as "idle for 3 days" are set in a settings file.

### Pausing apps

The user can pause a background app after a warning that says what may break. System processes cannot be paused. Paused apps show a Resume button, and quitting MacStetho resumes them all. After a crash, they are resumed at the next launch.

### Administrator rights

Off by default: items that need them show instructions instead. An advanced setting can turn them on. Until that setting is built, every such item, including some uninstalls and system-wide startup items, shows instructions.

When on, the app asks for the password every time, for one action from a fixed list, shows the exact change first, and installs no permanent background helper.

### Alerts

Only serious, lasting problems, such as a nearly full disk or an app stuck at high processor use. Each alert type has its own switch.

Alerts are macOS notifications, so they follow Do Not Disturb and Focus and stay in Notification Center. macOS draws them; the app supplies the title, the text and a picture of the doctor in the matching mood. Clicking one opens MacStetho at that problem. Notifications have no action buttons of their own, so every decision is taken inside the app. They use the standard macOS sound; a short sound of our own may be offered as an option later.

## 6. Privacy

This ranks above features.

- Scan data, file names and usage statistics are never sent anywhere.
- File, folder, project and tab names appear only on the local screen and in the full report.
- The internet is used only when a feature truly needs it. Every use is on a published list shown in the app, each with its own off switch. Today the list has one purpose: checking for and downloading updates.
- Saved history is encrypted.

### Reports

| | Full report | Shareable report |
|---|---|---|
| For | the user | pasting into an AI or sending to someone |
| Saved as | password-protected disk image | plain text |
| Names of files, folders, projects, tabs, sites, scripts | included | never, with no option to include them |
| App and system process names | included | chosen with checkboxes |

Shareable report rules:

- It is built only from an approved list of fields. Anything new is left out until a module allows it.
- The exact text is previewed before saving. It can also be copied.
- Checkbox choices are remembered. App and system names start ticked, except apps not seen before, which start unticked.
- It asks an AI to rank fixes, state risk and undo steps, and say "not sure" where data is missing.
- It includes what could not be checked and how many findings are ignored.
- It is detailed: machine, processor, memory, each app module, storage by type and age, startup, battery and trends, all as numbers and categories.

Agent access over MCP comes later, offers only shareable content, and starts read-only. Any action it gains later still needs the user's confirmation.

**Limit:** the app cannot stop another program that already runs with the user's permissions, such as a coding agent with file or screen access, from reading what is visible to the user.

## 7. Updates and distribution

- Public GitHub repository at `Mshardul/MacStetho`, licensed GPL-3.0, with a GitHub Pages website and downloadable releases.
- No paid Apple developer account. First install needs a manual security override, explained on the website.
- Updates come from GitHub releases using Sparkle. Each is signed with the project's own private key, and unsigned files are rejected.
- With auto-update on, updates download and install in the background, only after all current work has finished.
- Auto-update starts off; the app then notifies and installs on click. It also waits for the window to be closed. Paused apps are resumed before restart.
- The private signing key stays on the author's Mac with an offline backup, never in the repository.
- Every build is signed with the same self-made certificate, so macOS permissions should survive updates.
- Sparkle's system information sending stays off.
- The whole update path is tested on a fresh Mac user account or clean Mac before the first public release.

Git commits, pushes and releases are done by the author.

## 8. Name and look

- Name: **MacStetho**.
- Light doctor theme: Checkup (scan), Diagnosis (findings), Prescription (recommendations), Treatment (running an action), Medical record (history), Health report (reports), Specialist checkup (area or app scan).
- Risk labels, delete buttons and warnings stay in plain language.

**Before the first public release:** search "stetho" and "macstetho" in the USPTO, WIPO and Indian trademark registries, and review Apple's rules for using "Mac" in a product name. The trademark search has not been done.

## 9. Screen layout and visual style

MacStetho has its own strong identity: app-wide primary and secondary fonts and colours, icons, alerts and dialogs. Chosen direction:

- One dark style drawn like an X-ray film, with Syne for headings and IBM Plex Sans for text.
- Home shows the inside of the Mac, with the parts that need attention lit up.
- Treatment is worded as a patient chart and a prescription, and nothing runs without consent.
- The character is a Shih Tzu doctor in the "Classic" look: warm fur, white coat, stethoscope, topknot with a mint bow. This is the main icon: in the app, in the launcher and as the logo.
- The doctor has six moods:
  - Content: nothing needs attention.
  - Worried: one or two of four areas (processor, memory, disk, battery) need attention.
  - Pleading (puppy eyes): three or four areas need attention, to prompt action.
  - Puzzled (head tilt, question mark): an area could not be checked and nothing else needs attention.
  - Overjoyed (starry eyes): the user is about to act, an action is running or it has finished. The confirmations of Risky actions and of force quit use Attentive instead.
  - Attentive (round glasses, ears lifted): the user is confirming a Risky action or a force quit.
- A preference, on by default, lets the mood follow system health. When off, the doctor always stays content, apart from Overjoyed and Attentive during actions; findings and alerts do not change.
- The disk space warning is set in Settings > Checks: one unit (GB or percent of the disk) with two limits, "needs attention" and "serious". The defaults are 30 GB and 10 GB. A command may pass both units for that run, and either one then triggers the warning.
- Pressing Stop during a checkup discards that run and keeps the previous results.
- An area that has no check yet says "not built yet" and does not affect the doctor's mood.
- **Open:** what opens on launch after the first checkup. The author completes this view in the mockups (marked TODO on the Scan page) before it is planned or built.
- A missing permission is offered on the picture (home or disk map), at the part it affects, with a button. It never pushes other elements aside.
- The menu bar icon is a separate drawing made for small size: the whole dog, facing front, with a stethoscope around the neck. A dot at the bottom left, away from the chest piece, shows mood. Full colour by default, with a grey version as the second option.
- The panel that opens from the menu bar, and the app's own dialogs, are fully styled and colourful.
- The menu bar panel only reports. Its actions are the same in every state: Open MacStetho, Run checkup, Settings and Quit. Decisions are taken inside the app.
- The menu bar icon has a mood dot only when something is wrong or could not be checked.
- Each alert type is switched off in Settings.
- A message never pushes other content aside. It sits at the bottom of the left side of the window, in space that is otherwise empty.
- The health report sits under Record, as a tab next to the history.
- The side rail is grouped with dividers: Scan and Treat; Processor, Memory, Disk, Battery and Network; Apps and Startup. Record, Settings and About stay at the bottom.
- About is one rail item with two tabs, the app and the developer. The macOS menu's "About MacStetho" opens the same page.
- The developer tab exists to get visitors to contact the developer. It has the photo, name, headline and availability, a letter to users on the right, and buttons for email, LinkedIn, website, GitHub and resume, with "Copy email address" below them. Links open in the browser; the app sends nothing.
- "Email me" opens a draft in the user's mail app with the subject "Hello from MacStetho". It uses a tagged address (`+macstetho`), stored in the code in scrambled pieces. This stops simple address collectors only, not a person or an AI that reads the code.
- **Open, required before v1:** the developer tab's headline and middle block. Several mockups were rejected, the last three rounds because the content was not impressive enough. The letter's wording is a draft.

The living mockup set starts at [mockups/index.html](../../design/mockups/index.html). Its HTML holds no styling; all of it comes from shared CSS files, and screens are built from shared components.

Remaining screens are settled with mockups before they are built. The visual quality must be high.

## 10. Releases

v1 is the first public release. This table decides what is built when; the sections above describe each feature.

| Bucket | Features |
|---|---|
| **v1 must-have** | Processor, memory, network and battery monitoring; battery drain per app; Bluetooth device battery; history and trends; menu bar item; startup and background items; disk map and explorer; large and old files; caches and developer leftovers; installer files; project build folders; what grew since the last checkup; System Data breakdown; quit and force quit; phone backups and old iOS update files; local AI models; uninstall with leftovers; unused apps; Brave without an extension; VS Code; Docker; ignore list and limits; shareable report; self-update; website and releases |
| **v1 good-to-have** | Duplicate files; hidden system snapshots; synced cloud folder space; leftovers of removed apps; extensions and plugins; permissions review; graphics use; disk health; security health; new startup item alert; alerts; Mail; specialist checkups; backup status; crashing apps; moving files to an external drive; Intel app warnings; ports in use; restore and cleanup history |
| **v1 low-priority** (may slip to v2) | Similar photos; empty folders and broken links; Safari; Brave extension; temperature sensors; pausing apps; maintenance tasks; full report; administrator rights setting; scheduled checkup; Messages attachments |
| **Later** (v2 or after, re-ranked once v1 is done) | App update checks; similar videos and music; Music; cleanup when an app is moved to Trash; agent access over MCP; command-line version |

App update checks, when built, are off by default. Switching them on shows which servers will be contacted, since those requests reveal what is installed. Whether updates are also installed is not decided.

The risk levels and safety rules in section 5 and the privacy rules in section 6 are not ranked. They ship with the first feature they apply to.

Until the first public release the app is for internal use. Every page is in the side rail from the start, and an unbuilt one says "not built yet". All pages are built before any external user gets the app.

Features are grouped, ranked and planned one group at a time, as set out in the [feature list](2026-12-14-feature-list.md).

### Build order

All must-haves come first, then good-to-haves, then low-priority items. Must-haves in order:

1. App shell, module structure, privacy rules, ignore list and shareable report.
2. Monitoring, history, menu bar and startup items.
3. File scanner, disk map, cleanup and uninstall.
4. Brave, VS Code and Docker.
5. Website, releases and self-update.

## 11. Testing

- Tests use made-up data only. A coding agent helping to build the app does not run it against real data or read its real output.
- Tests plant fake private names and fail if any appears in a shareable report.
- Deletion rules are tested on temporary folders.

## 12. Left to the builder

Internal structure, storage format, interface framework details, sampling intervals, how long history is kept, and the settings file format.

## 13. Open points for later features

Found when the checkup engine was reviewed. Settle each when its feature is planned.

| Feature | Open point |
|---|---|
| App shell and home | Stop pressed before a checkup has begun is ignored. The screen must offer Stop only once it has begun, or the engine must remember it. |
| First slow check | A check that does not respond to Stop keeps running, and the next checkup starts another copy. |
| Shareable report | Only a finding's numbers say whether they may be shared. Its identity, explanation and action titles have no such mark, so a file check could put a path in one. |
