# Workstream D: Markdown rich mode

## Mission

Draw Markdown as rich, editable text in the same text view, without ever changing the underlying characters.

## Owns

- `Packages/MarkdownKit/`

## Scope

- Phase 0: the parser comparison and the evaluation of existing open-source code (see decision 0003).
- Mapping the syntax tree to ranges: markers, headings, emphasis, lists, task lists, quotes, code, links, images.
- Hiding marker characters except on the line being edited.
- Paragraph styles for blocks; attachments for checkboxes and images.
- The source and rich mode switch, keeping cursor and scroll position.
- Later releases: grid table editing, slash menu, block drag handles.

## Definition of done for every task

- Build, SwiftLint, SwiftFormat and tests pass.
- The change was tried in the running app (or, for CI and release tasks, in a real workflow run).
- `docs/roadmap.md` is ticked and affected docs are updated in the same pull request.
- A snapshot test per block type, in light and dark themes.
- A round-trip test proves that opening a fixture, switching modes and saving leaves the file byte-identical.

## Out of scope

- Plain-text editing and highlighting (workstream C).
- Export to other formats, diagrams and math, unless added to the roadmap.

## How to start a session

Read `AGENTS.md`, `docs/architecture/overview.md` and this brief. Take the
next open task under this workstream in `docs/roadmap.md`. Post a short plan
and wait for a yes before coding anything bigger than a small fix.
