#!/usr/bin/env bash
# Builds the Android APK for a GitHub release:
#
#   build/android-packages/Otter-<version>.apk
#   build/android-packages/Otter-android.apk   (the same file, for
#                                               releases/latest/download/…)
#   build/android-packages/SHA256SUMS
#
# For 64-bit ARM, which Windows programs need and nearly every phone has.
#
# Needs the release key in apps/otter/android/key.properties (storeFile,
# storePassword, keyAlias, keyPassword). Every release must use the same key,
# or Android won't install it over the one before. OTTER_ALLOW_DEBUG_KEY=1
# builds with the debug key anyway, to try the build.
set -euo pipefail
cd "$(dirname "$0")/.."

out=build/android-packages
version="$(sed -n 's/^version: *\([^+]*\).*/\1/p' apps/otter/pubspec.yaml)"
[[ -n "$version" ]] || { echo "No version in apps/otter/pubspec.yaml" >&2; exit 1; }

debug_key="${OTTER_ALLOW_DEBUG_KEY:-}"
if [[ ! -f apps/otter/android/key.properties && "$debug_key" != 1 ]]; then
  echo "No release key: apps/otter/android/key.properties is missing. See docs/releasing.md." >&2
  echo "OTTER_ALLOW_DEBUG_KEY=1 builds a test APK with the debug key." >&2
  exit 1
fi
# Without these Otter builds too, but with no Linux or Windows in it.
for library in third_party/proot/jniLibs/arm64-v8a/libproot.so third_party/virglrenderer/jniLibs/arm64-v8a/libvirgl.so third_party/pocketnt/jniLibs/arm64-v8a/libpocketnt.so; do
  [[ -f "$library" ]] || { echo "$library is missing: run git submodule update --init --recursive." >&2; exit 1; }
done

flutter pub get --enforce-lockfile
(cd apps/otter && flutter build apk --release --target-platform android-arm64)
apk=apps/otter/build/app/outputs/flutter-apk/app-release.apk

sdk="${ANDROID_HOME:-${ANDROID_SDK_ROOT:-$HOME/Library/Android/sdk}}"
apksigner="$(find "$sdk/build-tools" -name apksigner | sort -V | tail -1)"
[[ -n "$apksigner" ]] || { echo "No apksigner under $sdk/build-tools" >&2; exit 1; }
certificate="$("$apksigner" verify --print-certs "$apk")"
if [[ "$certificate" == *"CN=Android Debug"* && "$debug_key" != 1 ]]; then
  echo "The APK is signed with the debug key." >&2
  exit 1
fi

mkdir -p "$out"
rm -f "$out"/Otter-*.apk "$out/SHA256SUMS"
cp "$apk" "$out/Otter-$version.apk"
cp "$apk" "$out/Otter-android.apk"
(cd "$out" && shasum -a 256 "Otter-$version.apk" Otter-android.apk | tee SHA256SUMS)
