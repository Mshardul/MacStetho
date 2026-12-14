---
role: spec
created: 2026-12-14
last_updated: 2026-12-14
status: approved
---

# Mood preference

Group A in the [feature list](2026-12-14-feature-list.md), building on the [design doc](2026-12-13-macstetho-design.md).

## 1. Why

Some users want the findings without a doctor who looks worried. It is also the first choice made on screen, so it settles where such choices are saved.

## 2. Screen

Settings > General shows one switch and nothing else:

- "The doctor's mood follows your Mac"
- "Off: the doctor stays content. Findings and alerts do not change."

The other rows in the mockup arrive with their features.

## 3. Behaviour

- On by default. A change applies at once.
- Off: the doctor is content on every screen, including when something could not be checked. Actions, when built, still use Overjoyed and Attentive.
- Titles, speech and findings do not change.

## 4. Approaches considered: where the choice is saved

| Approach | Trade-off | Outcome |
|---|---|---|
| Two files, split by who writes them | Two places to look | **Chosen** |
| The app also writes the settings file | One file, but a save rewrites hand edits and can fail on a mistake made by hand | Rejected |
| macOS app preferences | The usual Mac way, but unlike the other files the app keeps and harder to test | Rejected |

## 5. The two files

Both are in the app's support folder.

| File | Written by | Holds |
|---|---|---|
| `settings.json` | the user, by hand | settings with no control on screen |
| `preferences.json` | the app only | choices made on screen |

- A setting lives in exactly one of them.
- The disk space limits are in `settings.json` today. When Settings > Checks gets its fields, they move to `preferences.json`.

### When things go wrong

| Case | Behaviour |
|---|---|
| No preferences file | Defaults, no message |
| File cannot be read, is damaged or is from a newer version | Defaults are used, a message says so, and the file is left alone |
| Saving fails, or the file is one of those above | The switch does not move and a message says it was not saved |

## 6. Testing

Made-up data only, with files in a temporary folder:

- A choice survives a restart.
- A damaged or newer file is left untouched.
- Switching the mood off changes the doctor's face and none of the words.

## 7. Left to the builder

The file format, type names and the wording of the two messages.
