---
role: spec
created: 2026-12-14
last_updated: 2026-12-14
status: approved
---

# Checkup and findings

Group A, first feature. Parent: [MacStetho design](2026-12-13-macstetho-design.md).

## Intent

A checkup reads the Mac, decides what is worth mentioning and explains it. Every other feature reads or acts on the result, so its shape is settled first.

**Goals**

- Highly modular and highly configurable.
- Usable without the interface, so a command line can be added without rework.
- Testable with made-up data only.

**Not in this feature**

- Screens. They belong to "App shell and home"; this feature is code and tests.
- Actions, confirmation and the activity log ("Treatment and safety").
- The ignore list and the report, which are their own features.
- Saving results, and what opens on the next launch (waiting for the author's view).
- The command line itself.

## Approaches

| Approach | Trade-off | Outcome |
|---|---|---|
| One Swift module per part | More setup; the compiler keeps parts apart | **Chosen** |
| One core module with folders | Less setup; separation depends on discipline | Rejected |
| Checks as plugins loaded at run time | Checks could be added without a release; a security risk | Rejected |

## Modules

| Module | Holds | May use |
|---|---|---|
| `MacStethoCore` | results, findings, the check and reader protocols | nothing |
| `MacStethoSettings` | defaults, the settings file, validation | Core |
| `MacStethoEngine` | runs checks and collects their results | Core, Settings |
| `MacStethoSystem` | the only code that reads the real Mac | Core |
| `DiskSpaceCheck` | the first check | Core, Settings |

Checks never use `MacStethoSystem` directly. They receive a reader, so tests pass a fake one. The app, and later the command line, connect the real one.

## A check

Each check has the four parts from the parent design:

- **Collect:** read facts through a reader.
- **Judge:** turn facts and settings into findings. No reading here.
- **Explain:** why the finding matters.
- **Act:** the actions a finding offers. Disk space offers none yet; cleanup arrives in group C.

Adding a check means adding a module and listing it where the app starts. The engine does not change.

## Results

Results are plain data that can be written out and read back.

- A check ends as **checked** (with zero or more findings) or **could not check** (with a reason). One failing check never stops the others.
- A finding has a stable identity (so it can be ignored later), an area, a level (**needs attention** or **serious**), its numbers, its explanation and its actions.
- Each number says whether it may appear in the shareable report. The default is no. *Replaced by report lines: see [Shareable report and ignore list](2026-12-14-report-and-ignore-design.md).*
- Risk levels (Safe, Careful, Risky) belong to actions, not findings.

An area with no check has no result. Home shows "not built yet", and it does not affect the doctor's mood.

## Running a checkup

- The engine runs the enabled checks together and reports progress as each one ends.
- **Stop** discards the run. The previous results stay.

## Disk space check

- Looks at the startup disk only.
- Free space is the figure Finder shows, so the two agree. It includes space macOS can reclaim by itself.
- Percent means percent of the disk's total size.
- **Needs attention** when free space is below the first limit, **serious** when below the second. Defaults: 30 GB and 10 GB.
- Limits are set in GB or percent. A run may be given both, and then either one triggers.
- "Serious" must be lower than "needs attention". If it is not, the last working limits stay in use and the problem is reported.

## Configuration

- Defaults live in code. The settings file holds only what the user changes. *Choices made on screen are saved apart from it: see [Mood preference](2026-12-14-mood-preference-design.md).*
- Configurable: each check's limits, which checks run, and which folders they search.
- User-written checks are left for later; the file format carries a version number so they can be added.
- A file that cannot be read means defaults are used and the user is told. The file is not overwritten.
- One value of the wrong kind affects only its own setting, and the user is told which. Disk limits keep the last working ones.
- A settings file over 1 MB, or one that is not an ordinary file, counts as unreadable.
- The format is JSON, kept in the app's Application Support folder.

The ignore list is different: the parent design stops cleanup when it cannot be read.

## Tests

- Fake readers only. No test reads the real Mac.
- Disk limits: just above, exactly at and just below each limit, in both units.
- Settings: missing file, unreadable file, unknown keys, limits the wrong way round.
- Engine: a failing check does not affect the others; Stop keeps the previous results.
- `MacStethoSystem` is kept thin, and the author checks it by hand.

## Left to the builder

Type and method names, how progress is reported, and the layout of the settings file.
