# Contributing to Otter

Thanks for helping 👋 Every bug report, idea and pull request counts.

> TL;DR
> 1. Found a bug? [Open an issue](https://github.com/SoFluffyOS/otter/issues/new/choose) with the steps.
> 2. Looking for something to do? Try [help wanted](https://github.com/SoFluffyOS/otter/issues?q=is%3Aissue+is%3Aopen+label%3A%22help+wanted%22).
> 3. Code? Read [AGENTS.md](AGENTS.md), run `./scripts/check.sh`, open a pull request.

## 🐛 Report a bug

Tell me what you did, what you expected and what happened instead, with your device and Otter's version. Is it about a Linux or Windows program? Say which one and where you got it.

Found a security problem? Please don't open an issue. See [SECURITY.md](SECURITY.md).

## 🏷️ Labels

| Label | What it says |
| --- | --- |
| `wip` | I'm working on it right now |
| `needs device` | It's built, and waits for a test on a real device. Yours counts |
| `help wanted` | I'd love some help, often because I don't have the hardware |
| `needs triage`, `needs info`, `confirmed` | Where a report stands |
| `area: …`, `os: …` | Which part of Otter, and where it runs. The forms set these |

## 💻 Write code

Set up once:

```bash
git clone --recurse-submodules https://github.com/SoFluffyOS/otter.git
cd otter
flutter pub get --enforce-lockfile
```

Then, for each change:

1. Comment on the issue, or open one, so two people don't build the same thing.
2. Make a branch: `feat/…`, `fix/…`, `docs/…` or `chore/…`.
3. Run `./scripts/check.sh`, or `./scripts/check.ps1` on Windows.
4. Open a pull request with a conventional commit as its title, such as `fix(desktop): …`, and `Closes #N` in its text. Not done yet? Open it as a draft.

A few things matter a lot here:

- **Privacy.** No analytics, no crash reporting, and no network use beyond what the person asked for and the daily check for a new Otter. Never log note text, file contents or terminal output.
- **A visible change gets a test**, and a line in [CHANGELOG.md](CHANGELOG.md).
- **Every string is translated.** Otter speaks English and Vietnamese. Unsure about the Vietnamese? Leave a note in the pull request and I'll help.
- **Screenshots go into the pull request**, not into the repository.
- **The desktop shell has its own repository.** Changes to windows, the dock or the look of Settings belong in [Fluffy Desktop](https://github.com/SoFluffyOS/fluffy_desktop).
- **Test with a build of your own.** `flutter build apk -P otter-id-suffix=.test` makes one that sits beside the Otter you use.

## 📜 License

By contributing, you agree that your code is released under [GPL-3.0](LICENSE).

Please also follow the [Code of Conduct](CODE_OF_CONDUCT.md).
