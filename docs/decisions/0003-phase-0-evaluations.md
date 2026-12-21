# 0003: Phase 0 evaluations

- Status: open
- Date: 2026-12-21

Three questions are answered by spikes in Phase 0. Each result replaces its
section here or becomes its own record.

## TextKit 1 or TextKit 2

Answered by [0004](0004-textkit-1.md): TextKit 1 with non-contiguous layout.

## Markdown parser for rich mode

Partly answered by [0005](0005-tree-sitter-highlighting.md): tree-sitter-markdown
is in use for highlighting. Still open for rich mode: the conformance check
against swift-markdown and the marker-coverage check (roadmap D1).

Compare the tree-sitter Markdown grammar (incremental, shared with
highlighting; confirm its license) with swift-markdown (Apache 2.0, built on
cmark-gfm). Criteria: source ranges for every marker, incremental updates,
GitHub-flavoured Markdown coverage, binary size.

## Existing open-source base

Edmund (https://github.com/I7T5/Edmund, Apache 2.0) is a native macOS Markdown
editor with inline live preview on AppKit and TextKit 2. Build it, run it on
the fixtures and the 10 MB file, and read its rich-mode code. Decide between
forking it as the base and keeping this codebase while reusing selected parts
with attribution. Default: keep this codebase and reuse parts.
