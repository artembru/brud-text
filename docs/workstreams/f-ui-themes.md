# Workstream F: UI and themes

## Mission

Keep the app minimal, monochrome and consistent, in light and dark.

## Owns

- `Packages/ThemeKit/`
- `App/Sources/Settings/`
- `App/Resources/` assets, including the app icon
- `docs/brand/`

## Scope

- Design tokens from `docs/brand/README.md` as the single source of colours and fonts.
- Light and dark themes for the interface, source mode and rich mode. Code has syntax colours (decision 0012); everything else is grey.
- Settings window (SwiftUI): font, size, line width, theme, default mode.
- App icon: the B mark with the word "text" under it.
- Window chrome: one toolbar row, sidebar hidden until a folder is open, no status clutter.

## Definition of done for every task

- Build, SwiftLint, SwiftFormat and tests pass.
- The change was tried in the running app (or, for CI and release tasks, in a real workflow run).
- `docs/roadmap.md` is ticked and affected docs are updated in the same pull request.
- Text contrast meets WCAG AA in both themes.
- No colour or font literal exists outside `ThemeKit`.

## Out of scope

- User-installable themes, custom CSS or theme files.
- Bundled fonts in the app interface.

## How to start a session

Read `AGENTS.md`, `docs/architecture/overview.md` and this brief. Take the
next open task under this workstream in `docs/roadmap.md`. Post a short plan
and wait for a yes before coding anything bigger than a small fix.
