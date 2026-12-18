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

## Layout

| Directory | Purpose |
|---|---|
| `apps/otter/` | Entry point, wiring and platform folders |
| `modules/<feature>/` | One feature each (desktop, monitor, runtime). Features don't import each other |
| `packages/otter_display/` | External display support |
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
- Screenshots in `docs/` are retaken only when a release is published, never during development.

## Privacy and devices

- No analytics, crash reporting or tracking SDKs. Otter reaches the network only for what the person asked: Debian's mirrors for Settings → Linux, and what they run in the Terminal.
- Never log file contents, note text, terminal output or anything else the person wrote.
- On a test phone, never uninstall, clear or read another app's data.

## Design rules

Otter's UI follows the design rules in [packages/fluffy_desktop/AGENTS.md](packages/fluffy_desktop/AGENTS.md#design-rules). Read them before any UI change, including in Otter's own modules. The ones most often missed:

- Every rounded corner is a superellipse: `roundedDecoration` and `ClipRSuperellipse`, never `BoxDecoration(borderRadius:)` or `ClipRRect`.
- Corners nest: the inner radius is the outer one minus the gap, and the gap is even.
- Islands are the default, and with islands there are no borders or dividers. Only focus, selection and errors draw an outline.
- Nothing jumps: hover, selection and focus never change a size.
