#!/usr/bin/env bash
# Prints one version's section of CHANGELOG.md, without its heading: the
# GitHub release notes.
#
#   scripts/release_notes.sh 0.1.0        the "## [0.1.0] - <date>" section
#   scripts/release_notes.sh Unreleased   what the next release will say
#
# Fails when the section is missing or empty, so a tag never ships without
# notes.
set -euo pipefail
cd "$(dirname "$0")/.."

version="${1:?Usage: scripts/release_notes.sh <version>}"

# $(...) drops the blank lines at the end, and awk those at the start.
notes="$(awk -v want="$version" '
  /^## \[/ {
    if (found) exit
    heading = $0
    sub(/^## \[/, "", heading)
    sub(/\].*$/, "", heading)
    if (heading == want) found = 1
    next
  }
  found && (started || NF) { started = 1; print }
' CHANGELOG.md)"

if [[ -z "$notes" ]]; then
  echo "CHANGELOG.md has no \"## [$version]\" section, or it is empty." >&2
  echo "Rename \"## [Unreleased]\" to \"## [$version] - $(date +%Y-%m-%d)\" before tagging." >&2
  exit 1
fi
printf '%s\n' "$notes"
