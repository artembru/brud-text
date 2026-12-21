#!/usr/bin/env bash
# Prints the current version, or bumps it.
#   scripts/version.sh                     prints the version in VERSION
#   scripts/version.sh bump patch|minor|major
# A bump writes VERSION, turns the changelog's Unreleased section into the new
# version with today's date, commits those two files and adds the tag vX.Y.Z.
# Nothing is pushed.
set -euo pipefail
cd "$(dirname "$0")/.."

current=$(tr -d '[:space:]' < VERSION)
if ! [[ $current =~ ^([0-9]+)\.([0-9]+)\.([0-9]+)$ ]]; then
    echo "VERSION must be X.Y.Z, found '$current'" >&2
    exit 1
fi

if [ $# -eq 0 ]; then
    echo "$current"
    exit 0
fi

if [ "$1" != bump ] || [ $# -ne 2 ]; then
    echo "Usage: scripts/version.sh [bump patch|minor|major]" >&2
    exit 1
fi

major=${BASH_REMATCH[1]} minor=${BASH_REMATCH[2]} patch=${BASH_REMATCH[3]}
case $2 in
    patch) patch=$((patch + 1)) ;;
    minor) minor=$((minor + 1)); patch=0 ;;
    major) major=$((major + 1)); minor=0; patch=0 ;;
    *) echo "Bump part must be patch, minor or major" >&2; exit 1 ;;
esac
next="$major.$minor.$patch"

if git rev-parse -q --verify "refs/tags/v$next" >/dev/null; then
    echo "Tag v$next already exists" >&2
    exit 1
fi
if ! grep -q '^## \[Unreleased\]' CHANGELOG.md; then
    echo "CHANGELOG.md has no '## [Unreleased]' section" >&2
    exit 1
fi

echo "$next" > VERSION
today=$(date +%Y-%m-%d)
awk -v heading="## [$next] - $today" '
    /^## \[Unreleased\]/ && !done { print; print ""; print heading; done = 1; next }
    { print }
' CHANGELOG.md > CHANGELOG.md.tmp && mv CHANGELOG.md.tmp CHANGELOG.md

git commit --quiet -m "chore: release $next" -- VERSION CHANGELOG.md
git tag -a "v$next" -m "Brud Text $next"
echo "Version $next committed and tagged v$next (not pushed)."
