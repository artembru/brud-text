# Workstream E: Files and workspace

## Mission

Make files and folders safe and fast to work with: nothing the user typed is ever lost.

## Owns

- `Packages/WorkspaceKit/`

## Scope

- Document model: load and save with encoding and line-ending detection.
- Autosave and recovery of unsaved buffers.
- Session restore: open tabs, cursor positions, window layout.
- Folder sidebar tree with file watching and external-change detection.
- Quick open with fuzzy matching.
- The single access layer for persisted state, with a version number and tested migrations for every stored format.

## Definition of done for every task

- Build, SwiftLint, SwiftFormat and tests pass.
- The change was tried in the running app (or, for CI and release tasks, in a real workflow run).
- `docs/roadmap.md` is ticked and affected docs are updated in the same pull request.
- Every code path that can lose text (save, autosave, reload, restore) has tests, including failure cases such as a full disk or a deleted file.

## Out of scope

- Git integration, remote files, sync.
- Search across files, unless added to the roadmap.

## How to start a session

Read `AGENTS.md`, `docs/architecture/overview.md` and this brief. Take the
next open task under this workstream in `docs/roadmap.md`. Post a short plan
and wait for a yes before coding anything bigger than a small fix.
