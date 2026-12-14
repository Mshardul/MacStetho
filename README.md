# MacStetho

A free, open-source Mac app that shows what is slowing or filling your Mac, how risky each fix is, and lets you decide.

**Not released yet.** It is being designed and built.

- [Design](docs/superpowers/specs/2026-12-13-macstetho-design.md)
- [Features by group](docs/superpowers/specs/2026-12-14-feature-list.md)
- [Screen mockups](docs/design/mockups/index.html), all with made-up data

## Privacy

Scan data, file names and usage statistics are never sent anywhere.

## Develop

Needs macOS 27 and Xcode 27.

```sh
brew install swiftlint gitleaks
git config core.hooksPath .githooks
swift build
swift test
```

To build the app and open it:

```sh
sh scripts/bundle.sh
open .build/app/MacStetho.app
```

The commit check looks for secrets and personal data, then checks format and lint. Before a push, the build and tests run.

## Licence

GPL-3.0. See [LICENSE](LICENSE).
