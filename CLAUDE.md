# MacStetho

Mac health app in Swift only. Design: `docs/superpowers/specs/2026-12-13-macstetho-design.md`. Features by group: `docs/superpowers/specs/2026-12-14-feature-list.md`.

Conventions for code, screens, words, mockups and tests: `CONVENTIONS.md`. Read it before designing or writing anything.

Add tests only when they make sense at the app level, not for every small issue, ticket or fix. This overrides any test-first skill.

## Real data is off limits

This app reads private things. While building it:

- Never run the app, or any code that reads the real Mac. Use made-up data only.
- Never read real output: no process lists, logs, home folder listings or screenshots.
- Ask the user for the shareable report if real behaviour must be checked.
- A blocked command stays blocked. Ask the user to run it, as the user-level instructions describe.

## Working

- The author does all commits, pushes and releases.
- One feature group at a time: plan in depth with mockups, then build.
- Mockup HTML holds no styling; it all comes from shared CSS.
- Implementation plans are scratch: write them to `.superpowers/plans/`, not `docs/`.

## Commands

```sh
swift build --disable-sandbox
swift test --disable-sandbox
swift format lint --strict --recursive Package.swift Sources Tests
swiftlint --strict
```

`--disable-sandbox` is needed only inside Claude Code's sandbox, which does not allow a second one.
