---
role: spec
created: 2026-12-14
last_updated: 2026-12-14
status: approved
---

# Shareable report and ignore list

The next piece of Group A in the [feature list](2026-12-14-feature-list.md), building on the [design doc](2026-12-13-macstetho-design.md). Items marked **(proposed)** were filled in while writing and were not discussed.

## 1. Why

- The shareable report lets real behaviour be checked without anyone else reading the Mac.
- Its privacy rules are cheaper to settle while there is one check than after many.
- The ignore list lets a user silence a finding they have already judged.

## 2. Scope

**In:**

- A health report under Record: preview, Copy, Save as text.
- A first Treat page: the findings list and a detail panel with "Ignore this".
- The ignore list: saved on the Mac, listed in Settings > Ignored, with "Stop ignoring".

**Out:**

- The full report.
- App name checkboxes, until a check collects app names.
- Selecting and treating findings.
- "Add to ignore list" for files, folders and apps. It comes with the file scanner, which is where its matching rules can be tested.

**It has failed if** a private name can reach the report, or the app states something untrue about an ignored problem.

## 3. Approaches considered: what text the report may hold

| Approach | Trade-off | Outcome |
|---|---|---|
| Each check writes its own report lines | New checks stay self-contained and the compiler enforces the rule | **Chosen** |
| One central list in the report code | Easiest to audit, but every new check edits it | Rejected |
| A safe-to-share mark on every text field | Reuses finding wording, but one wrong mark leaks a name | Rejected |

## 4. The report

### What keeps it safe

- A check gives report lines. A line is a label typed into the code plus numbers with units. A label cannot be built from anything read at run time.
- A finding's identity, title, explanation and action titles never enter the report. Neither do number names, check identities or anything from the settings file.
- The compiler enforces the label rule: the label is stored as a `StaticString`. Report lines travel beside a check's result and are never written out or read back, so saved history will not be able to rebuild them.
- A line can hold fixed words around its numbers, as in "15 GB free of 256".
- **(proposed)** When app names arrive, they are a separate kind of field that always carries its own checkbox. Categories are fixed words typed into the code.
- The one text read from the Mac is the chip name, printed by the report code itself.
- A check that gives no lines adds nothing to the report.
- **(proposed)** The `isShareable` mark on numbers is removed, so there is one rule, not two.

This settles the "Shareable report" row in section 13 of the design doc. It replaces the shareable mark described in the checkup and app shell designs.

### Contents

Made-up figures:

```
MacStetho health report
Ask: rank the fixes, give risk and how to undo each.
Say "not sure" where data is missing.

Checked      2026-12-14 10:30
Machine      Apple M1, 8 GB
Disk         15 GB free of 256

Not checked  processor, memory, battery, network, apps, startup (not built yet)
Ignored      1 finding
```

- "Checked" is when that checkup ran.
- "Not checked" lists, by a fixed name, each check that was switched off, had no permission, could not be read or failed. It uses the settings of that checkup, not the current ones.
- **(proposed)** Areas with no check at all are listed as not built yet, so a reader does not take silence for health.
- **(proposed)** "Ignored" counts the current findings that are hidden, not the entries in the list.
- Ignoring a finding does not remove its numbers. The report holds measurements.
- If the ignore list cannot be read, the Ignored line says so instead of giving a count.

### Screen

- Record has two tabs, History and Health report. History says "not built yet".
- The preview is the exact text that Copy and Save as text produce, even if a checkup finishes while the save panel is open.
- If the chip or memory could not be read, the Machine line says so.
- Save as text uses the standard macOS save panel.
- **(proposed)** Before the first checkup, the tab says to run one and offers the button.

## 5. The Treat page

- A list of the current findings that are not ignored. Each row has the finding's title and its numbers.
- Choosing one shows its detail: title, explanation, numbers and "Ignore this".
- Ignoring acts at once, without a confirmation. It can be undone in Settings.
- With nothing chosen, the doctor sums up.
- Empty states: nothing checked yet; a check could not run; every check is switched off; nothing to treat; everything found is ignored, with "See ignored".
- "Nothing to treat" says that only the disk was checked. The doctor's summary claims only what was checked, not the trends or space to free shown in the mockup.
- "Ignore this" is shown for every finding, with or without an action.
- No checkboxes, risk tags or totals until a finding has an action.

Each finding gains a short title, typed into the code.

## 6. Ignored findings on the home screen

- The area is labelled "Ignored" and keeps its number.
- It does not worry the doctor.
- The speech names the level, "Your disk is running low." or "Your disk is almost full.", followed by "You asked me to leave it alone."
- **(proposed)** The title is "Disk warning ignored". The area is never called healthy.

## 7. The ignore list

- It holds the identities of ignored findings, the level each had and when it was ignored.
- An ignore covers one situation. When a successful check finds the problem gone or worse, the entry is removed and a worse finding is shown like any other. A milder level stays ignored. A check that failed or was switched off removes nothing.
- It is saved as a file only the user can read. It is not encrypted yet, since it holds only the app's own fixed text. Encryption comes before file or folder names can enter it, designed together with history once the signing certificate can be tested.
- Each entry also keeps the finding's title, so Settings can show it when no current finding matches.
- It is read off the main thread. Findings, the report's count and "Ignore this" wait until it has been read.
- **(proposed)** Settings shows only the Ignored tab for now. The other tabs say "not built yet". *General has since been built: see [Mood preference](2026-12-14-mood-preference-design.md).*

### When things go wrong

| Case | Behaviour |
|---|---|
| No list yet | Empty list, no message |
| File cannot be read or is damaged | Every finding is shown, "Ignore this" is off, and Settings > Ignored says why, with "Try again", "Show the file" and "Start a new list" |
| Saving an ignore fails | The finding stays shown and a message says it was not saved |
| Saving "Stop ignoring" fails | The entry stays listed and a message says it was not saved |

- **(proposed)** "Start a new list" sets the old file aside under a new name and does not delete it.
- The file is written in one step, and a file in a newer format is never written over.
- Mockup wording changes: the unreadable state says "I cannot read your ignore list, so I am showing everything." and does not mention cleanup. The Ignored tab's help says "I leave these alone unless they get worse. Press Ignore this on anything I find." There is no "Add to ignore list" button.
- When cleanup is built, it must not run while the list cannot be read.

## 8. Testing

- Made-up data only, with the list in a temporary folder.
- A check with fake private names in every finding text must leave none of them in the report.
- The fake names are also planted in number names, check identities and settings values.
- Each row of the table in section 7 has a test.
- The preview and the lists keep their content apart from their scrolling, so screen tests can draw it.

## 9. Constraints

- Swift only. Mockups already exist for the report, the Treat page and Settings > Ignored; they are followed except where this document narrows them.
## 10. Left to the builder

Internal types, the file format and location, and how the report is assembled.
