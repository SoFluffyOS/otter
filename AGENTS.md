# AGENTS.md

Guidance for agents working in this repository. `CLAUDE.md` is a symlink to this file: edit this one.

## Project

Otter is an Android-first desktop in Flutter: Notes, Files, Settings and a Terminal on one screen, on the phone, in a window on Windows or Linux, or in a browser. On Android, Settings → Linux installs Debian through a bundled PRoot. See [README.md](README.md) for running it and for the project structure.

## Commands

```sh
git -c protocol.file.allow=always submodule update --init --recursive
flutter pub get --enforce-lockfile
./scripts/check.sh --shared    # format, analyze and test Otter and the shared packages (check.ps1 on Windows)
cd modules/runtime && flutter test --timeout 30s
cd apps/otter && flutter run -d <device>
```

Always run tests with a per-test limit (`--timeout`) and an outer one on the command, so a hung test can't stall a run.

## How work moves

- The backlog is in [GitHub issues](https://github.com/SoFluffyOS/otter/issues). The one being worked on has the label `wip`: add it when you start, and take it off when you stop.
- Every change goes through a pull request from a branch (`feat/…`, `fix/…`, `docs/…`, `chore/…`), never straight to `main`. Its title is a conventional commit, and `Closes #N` links the issue. Unfinished work is a draft.
- Found something that isn't part of the change? Open an issue for it.
- A change people will notice gets a line under **Unreleased** in [CHANGELOG.md](CHANGELOG.md).
- Only the maintainer tags a release: [docs/releasing.md](docs/releasing.md).

## Layout

| Directory | Purpose |
|---|---|
| `apps/otter/` | Entry point, wiring and platform folders |
| `modules/<feature>/` | One feature each (android_apps, desktop, linux_apps, monitor, runtime, updates, windows_apps). Features don't import each other |
| `packages/otter_display/` | External display support |
| `packages/otter_install/` | What installers share: downloads, cancelling, free space, the install panel |
| `packages/otter_pictures/` | Shows programs' pictures on Android without a copy through Dart |
| `packages/otter_programs/` | What programs from another system share: the waiting window, typing |
| `packages/wayland_server/` | The Wayland protocol in pure Dart (submodule, its own repo). Change it there first, like Fluffy Desktop |
| `packages/fluffy_desktop/` | The desktop shell (submodule): windows, dock, Settings, Files, the design system |
| `third_party/<name>/` | One submodule per third-party project, with its source, license and build script |

Dependencies point one way: `apps` → `modules` → `packages`. Packages never import modules or apps.

## Conventions

- Conventional commits: `feat(runtime): …`, `fix(desktop): …`. Never reword published history.
- A change to `packages/fluffy_desktop` is committed and pushed there first, then the submodule pointer here (`chore(desktop): …`).
- Each third-party project gets its own repository and submodule under `third_party/`, never a shared folder. Ship its license in `apps/otter/assets/licenses/`.
- Every visible change gets a test that pins it.
- Dispose every controller, listener, subscription and timer. Wrap a future you mean not to await in `unawaited(...)`.
- Docs speak to one reader in plain words, with no marketing words (seamless, effortless, unlock, blazing).
- The README is also in [Vietnamese](README.vi.md) and [Chinese](README.zh-CN.md): change all three together. Write them the way people there talk about tech (app, file, root, build stay as they are in Vietnamese), not word by word. Menu names are the ones Otter shows: Vietnamese ones in Vietnamese, English ones in Chinese.
- Screenshots live in [issue #1](https://github.com/SoFluffyOS/otter/issues/1), never in the repository, and the README links there. Retake them only when a release is published.

## Strings and languages

Otter speaks English and Vietnamese, and every string goes through a catalog from day one. The design is [packages/fluffy_desktop/docs/design/l10n.md](packages/fluffy_desktop/docs/design/l10n.md).

- Each module keeps its strings in `lib/l10n/arb/<module>_en.arb` (with `_vi.arb` beside it) and reads them with `context.<module>L10n` in widgets or `<module>L10n()` elsewhere. Run `flutter gen-l10n` in the module after editing an ARB file; the generated code is committed.
- Never type English into a widget: `apps/otter/test/l10n_test.dart` fails on it, and on translations that lack a key or a placeholder.
- Never keep translated text in a model, view model or field built once: keep an id or an enum and look the text up when it shows. Enum labels are getters.
- Never build a sentence from pieces. Every count is an ICU plural. Add a `@key` description when a word could be a verb or a noun.
- Stays English: logs, ids, preference keys, file names, commands and their output, key names, and the names Otter, Debian, PRoot, Linux and Android.
- Dates and numbers go through `intl` with `FluffyL10n.current`, never by hand.
- Vietnamese follows Ferret's word list (`docs/contributing/translating.md` in Ferret).

## Privacy and devices

- No analytics, crash reporting or tracking SDKs. Otter reaches the network only for what the person asked, and once a day to ask GitHub for its newest version, which Settings → Updates turns off. What they ask for: Debian's mirrors for Settings → Linux, Microsoft's servers for Settings → Windows and the runtime a Windows program lacks, and what they run in the Terminal or in Windows.
- Never log file contents, note text, terminal output or anything else the person wrote.
- On a test phone, never uninstall, clear or read another app's data.

## Design rules

Otter's UI follows the design rules in [packages/fluffy_desktop/AGENTS.md](packages/fluffy_desktop/AGENTS.md#design-rules). Read them before any UI change, including in Otter's own modules. The ones most often missed:

- Every rounded corner is a superellipse: `roundedDecoration` and `ClipRSuperellipse`, never `BoxDecoration(borderRadius:)` or `ClipRRect`.
- Corners nest: the inner radius is the outer one minus the gap, and the gap is even.
- Islands are the default, and with islands there are no borders or dividers. Only focus, selection and errors draw an outline.
- Nothing jumps: hover, selection and focus never change a size.
