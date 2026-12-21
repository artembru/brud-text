# Workstream C: Editor core

## Mission

Own the text view: fast, correct plain-text editing with syntax highlighting, behind the EditorEngine protocol.

## Owns

- `Packages/EditorKit/`
- `docs/architecture/editor-api.md` (the contract other workstreams build against)

## Scope

- Phase 0 spike: TextKit 1 against TextKit 2 (see decision 0003).
- The `EditorEngine` protocol and its `NSTextView` implementation.
- Syntax highlighting through tree-sitter for Markdown, JSON, YAML and a small fixed set of languages.
- Line numbers, current-line highlight, soft wrap, indentation, column selection.
- Find and replace, including regular expressions.
- Large-file behaviour: lazy layout and background parsing.
- Later release: multi-cursor editing.

## Definition of done for every task

- Build, SwiftLint, SwiftFormat and tests pass.
- The change was tried in the running app (or, for CI and release tasks, in a real workflow run).
- `docs/roadmap.md` is ticked and affected docs are updated in the same pull request.
- The performance budgets for typing, scrolling and opening a 10 MB file hold in the benchmark suite.
- No text-system type appears in a public signature.

## Out of scope

- Rich-mode drawing (workstream D), which builds on hooks this workstream provides.
- Windows, tabs and menus (workstream B).

## How to start a session

Read `AGENTS.md`, `docs/architecture/overview.md` and this brief. Take the
next open task under this workstream in `docs/roadmap.md`. Post a short plan
and wait for a yes before coding anything bigger than a small fix.
