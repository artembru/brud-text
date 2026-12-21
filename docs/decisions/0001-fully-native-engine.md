# 0001: Fully native editor engine

- Status: accepted
- Date: 2026-12-21

## Context

Three engines were compared for the source and rich Markdown views: a bundled
web editor inside a native window, a hybrid (native source view, web rich
view), and a fully native text view.

## Decision

The editor is fully native: the system `NSTextView`, with tree-sitter
highlighting and a custom rich-mode layout layer. There is no web view.

## Consequences

- The text in memory is always the file content, so rich mode cannot rewrite a
  file. No Markdown serializer is needed.
- The app stays small and uses system text behaviour: undo, spell check, input
  methods, services.
- Rich mode is custom work. Tables, block drag handles and multi-cursor editing
  are expensive and are staged after the first release.
- Developers report reliability problems with TextKit 2 in long documents.
  The engine sits behind the `EditorEngine` protocol, and the TextKit version
  is decided by a Phase 0 spike (see 0003).
