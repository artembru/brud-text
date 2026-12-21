# Workstream G: Packaging and release

## Mission

Make installing and updating effortless for non-technical users.

## Owns

- `scripts/release.sh`
- `.github/workflows/release.yml`
- The Sparkle update feed
- The Homebrew cask in the separate `homebrew-brud` tap repository

## Scope

- Universal build, Developer ID signing, hardened runtime, notarization, stapling.
- A DMG with a drag-to-Applications layout.
- Publishing to GitHub Releases on a version tag, with release notes from `CHANGELOG.md`.
- Sparkle integration and a signed update feed.
- Homebrew cask updated by the release workflow.
- Install section in the README.

## Definition of done for every task

- Build, SwiftLint, SwiftFormat and tests pass.
- The change was tried in the running app (or, for CI and release tasks, in a real workflow run).
- `docs/roadmap.md` is ticked and affected docs are updated in the same pull request.
- A fresh Mac installs the released DMG with no security warning, and the next version arrives through the in-app update.
- No credential is stored in the repository; every key is listed in `.env.example`.

## Out of scope

- Mac App Store distribution.
- Analytics or crash reporting that sends data anywhere.

## How to start a session

Read `CLAUDE.md`, `docs/architecture/overview.md` and this brief. Take the
next open task under this workstream in `docs/roadmap.md`. Post a short plan
and wait for a yes before coding anything bigger than a small fix.
