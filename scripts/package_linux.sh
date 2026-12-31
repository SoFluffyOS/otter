#!/usr/bin/env bash
# Builds the Linux tarball for a GitHub release, on Linux:
#
#   build/linux-packages/Otter-<version>-linux-<x64|arm64>.tar.gz
#   build/linux-packages/SHA256SUMS
#
# It unpacks to one folder. Run otter in it.
set -euo pipefail
cd "$(dirname "$0")/.."

[[ "$(uname -s)" == Linux ]] || { echo "Flutter builds a Linux app on Linux only." >&2; exit 1; }
case "$(uname -m)" in
  x86_64) arch=x64 ;;
  aarch64 | arm64) arch=arm64 ;;
  *) echo "Unsupported machine: $(uname -m)" >&2; exit 1 ;;
esac

out=build/linux-packages
version="$(sed -n 's/^version: *\([^+]*\).*/\1/p' apps/otter/pubspec.yaml)"
[[ -n "$version" ]] || { echo "No version in apps/otter/pubspec.yaml" >&2; exit 1; }
name="Otter-$version-linux-$arch"

flutter pub get --enforce-lockfile
(cd apps/otter && flutter build linux --release)

stage="$(mktemp -d)"
trap 'rm -rf "$stage"' EXIT
cp -R "apps/otter/build/linux/$arch/release/bundle" "$stage/$name"
cp LICENSE "$stage/$name/"

mkdir -p "$out"
rm -f "$out"/Otter-*.tar.gz "$out/SHA256SUMS"
tar -C "$stage" --owner=0 --group=0 -czf "$out/$name.tar.gz" "$name"
(cd "$out" && sha256sum "$name.tar.gz" | tee SHA256SUMS)
