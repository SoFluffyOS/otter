#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."

resolve=(pub get --enforce-lockfile)
shared=false
shared_args=()
web=false
linux=false
apk=false
for argument in "$@"; do
  case "$argument" in
    --offline) resolve+=(--offline); shared_args+=(--offline) ;;
    --shared) shared=true ;;
    --build-apk) apk=true ;;
    --build-web) web=true; shared_args+=(--build-web) ;;
    --build-linux) linux=true; shared_args+=(--build-linux) ;;
    *) echo "Usage: $0 [--offline] [--shared] [--build-web] [--build-linux] [--build-apk]" >&2; exit 2 ;;
  esac
done

if [[ ! -f packages/fluffy_desktop/pubspec.yaml ]]; then
  echo "Initialize the local Fluffy Desktop submodule first. See README.md." >&2
  exit 1
fi
if [[ ! -f packages/fluffy_desktop/packages/sofluffy_ui/pubspec.yaml ]]; then
  echo "Initialize the nested design kit first. Run git submodule update --init --recursive." >&2
  exit 1
fi
if $shared; then
  # The bash of macOS takes an empty list for an unset one.
  bash packages/fluffy_desktop/scripts/check.sh ${shared_args[@]+"${shared_args[@]}"}
fi

# Check owned sources only. Build folders can contain links to the SDK cache.
if grep -rinE 'material_ui|cupertino_ui|package:flutter/(material|cupertino)|uses-material-design[[:space:]]*:[[:space:]]*true' \
  --include='*.dart' --include=pubspec.yaml pubspec.yaml apps/otter/{lib,test,integration_test,pubspec.yaml} modules/android_apps/{lib,test,pubspec.yaml} modules/desktop/{lib,test,pubspec.yaml} modules/linux_apps/{lib,test,pubspec.yaml} modules/monitor/{lib,test,pubspec.yaml} modules/runtime/{lib,test,pubspec.yaml} modules/updates/{lib,test,pubspec.yaml} modules/windows_apps/{lib,test,pubspec.yaml} packages/otter_display/{lib,pubspec.yaml} packages/otter_install/{lib,test,pubspec.yaml} packages/otter_pictures/{lib,pubspec.yaml} packages/otter_programs/{lib,test,pubspec.yaml}; then
  echo "Use sofluffy_ui for desktop controls." >&2
  exit 1
fi
screenshots=$(find docs -type f \( -iname '*.png' -o -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.webp' -o -iname '*.gif' \))
if [[ -n "$screenshots" ]]; then
  printf 'Put screenshots in issue #1, not in the repository.\n%s\n' "$screenshots" >&2
  exit 1
fi

flutter "${resolve[@]}"
dart format --output=none --set-exit-if-changed apps/otter/{lib,test,integration_test} modules/android_apps/{lib,test} modules/desktop/{lib,test} modules/linux_apps/{lib,test} modules/monitor/{lib,test} modules/runtime/{lib,test} modules/updates/{lib,test} modules/windows_apps/{lib,test} packages/otter_display/lib packages/otter_install/{lib,test} packages/otter_pictures/lib packages/otter_programs/{lib,test}
dart analyze --fatal-infos apps/otter modules/android_apps modules/desktop modules/linux_apps modules/monitor modules/runtime modules/updates modules/windows_apps packages/otter_display packages/otter_install packages/otter_pictures packages/otter_programs
failed=()
for member in packages/otter_install packages/otter_programs modules/android_apps modules/desktop modules/linux_apps modules/monitor modules/runtime modules/updates modules/windows_apps apps/otter; do
  echo "Testing $member"
  (cd "$member" && flutter test --no-pub --timeout 60s --reporter expanded) || failed+=("$member")
done
if [[ ${#failed[@]} -gt 0 ]]; then
  echo "Tests failed in: ${failed[*]}" >&2
  exit 1
fi

cd apps/otter
if $apk; then
  flutter build apk --debug --no-pub
fi
if $web; then
  flutter build web --release --no-pub --no-web-resources-cdn --no-wasm-dry-run
fi
if $linux; then
  flutter build linux --release --no-pub
fi
