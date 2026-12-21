# 0005: tree-sitter for highlighting

- Status: accepted
- Date: 2026-12-21
- Partly answers the parser question of 0003; rich mode (D1) still needs its
  conformance check.

## Context

Highlighting (C3) needs an incremental parser. The architecture overview
allows a parser and highlighting as dependencies. The research brief
recommended SwiftTreeSitter, Neon and the tree-sitter Markdown grammar. The
owner approved adding them on 2026-12-21.

## Decision

Two packages, pinned to exact versions in `Packages/EditorKit/Package.swift`
and recorded in `Package.resolved`:

| Package | Version | Revision | License | Role |
| --- | --- | --- | --- | --- |
| [swift-tree-sitter](https://github.com/tree-sitter/swift-tree-sitter) | 0.10.0 | `f97df58` | BSD-3-Clause | Swift API for parsing and queries |
| [tree-sitter](https://github.com/tree-sitter/tree-sitter) (pulled in by swift-tree-sitter) | 0.25.10 | `da6fe9b` | MIT | The parser runtime |
| [tree-sitter-markdown](https://github.com/tree-sitter-grammars/tree-sitter-markdown) | 0.5.4 | `41ff24a` | MIT | Markdown block and inline grammars with highlight queries |

Neon is not used. Its latest release (0.6.0) depends on SwiftTreeSitter under
its old address (`ChimeHQ/SwiftTreeSitter`), which clashes with the address the
grammar uses, and it pulls in a fourth package. The highlighter it would have
provided is about 150 lines in `EditorKit` instead (`SyntaxHighlighter`).

SwiftTreeSitter's `LanguageLayer` was tried for the Markdown inline grammar and
dropped: after some structural edits it kept stale inline ranges, so the
incremental result differed from a fresh parse. The highlighter now keeps the
block tree incremental and parses inline text afresh for the visible range
only. A test makes 300 random edits and checks the result against a fresh
parse.

## Consequences

- Colours are temporary layout attributes: they never enter the undo stack or
  the file.
- Size: the two Markdown grammars link to about 0.8 MB and the runtime to about
  0.5 MB per architecture before compression. That is inside the 15 MB budget.
- Speed (Apple M2, `scripts/benchmark.sh`): in the highlighted 10,000-line
  fixture, p95 is 7.5 ms per keystroke and 11.6 ms per page down, against a
  16 ms frame.
- Files over 5,000,000 UTF-16 units are not highlighted, so typing never waits
  on a parse. Background parsing can lift this later.
- Code-fence languages (C7) need one grammar package each, recorded here or in
  a new record with its license and size.
