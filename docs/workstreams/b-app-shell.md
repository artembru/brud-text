# Workstream B: App shell

## Mission

Build the thin AppKit layer: the app lifecycle, windows, tabs, menus and commands that host the editor.

## Owns

- `App/Sources/AppMain/`: app delegate, main menu, command routing
- `App/Sources/Windowing/`: windows, native tabs, layout with the sidebar slot

## Scope

- Document-based app lifecycle: new, open, save, save as, close, reopen.
- Native window tabs, one document per tab, shown in our own tab strip.
- Full main menu with standard shortcuts; the mode switch command for Markdown documents.
- Hosting the `EditorEngine` view and the workspace sidebar provided by other workstreams.
- Standard macOS behaviour: window restoration, full screen, drag a file onto the Dock icon.

## Definition of done for every task

- Build, SwiftLint, SwiftFormat and tests pass.
- The change was tried in the running app (or, for CI and release tasks, in a real workflow run).
- `docs/roadmap.md` is ticked and affected docs are updated in the same pull request.
- No logic in the app target that could live in a package.

## Out of scope

- Text editing, highlighting and find (workstream C).
- File tree, quick open, autosave and session data (workstream E).
- Colours, fonts and the settings window (workstream F).

## How to start a session

Read `CLAUDE.md`, `docs/architecture/overview.md` and this brief. Take the
next open task under this workstream in `docs/roadmap.md`. Post a short plan
and wait for a yes before coding anything bigger than a small fix.
