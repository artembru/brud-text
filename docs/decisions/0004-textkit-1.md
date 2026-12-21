# 0004: TextKit 1 with non-contiguous layout

- Status: accepted
- Date: 2026-12-21
- Answers the first question of 0003.

## Context

Spike C1 compared TextKit 1 (`NSLayoutManager`) and TextKit 2
(`NSTextLayoutManager`) in a plain `NSTextView` on the generated fixtures
(`scripts/make-fixtures.sh`). The harness is
[`assets/0004-textkit-benchmark.swift`](assets/0004-textkit-benchmark.swift):
an off-screen 900 × 700 window, 13 pt monospaced font, optimised build. Run on
an Apple M2, macOS 27.3.

Results on the 10 MB file (10.4 million UTF-16 units):

| Measure | TextKit 1, contiguous | TextKit 1, non-contiguous | TextKit 2 |
| --- | --- | --- | --- |
| Open to first screen | 94 ms | 81 ms | 64 ms |
| Jump to end of document | 5,807 ms | 28 ms | 12,085 ms |
| Page down, p95 / worst | 0.1 / 1.0 ms | 4.1 / 5.6 ms | 2.8 / 2,129 ms |
| Document height changes over 400 page-downs | 0 | 165 | 399 |
| Keystroke near the top + re-colour visible text, median | 5,238 ms | 3.4 ms | 2,023 ms |
| Hide marker characters, text unchanged | Yes | Yes | No public API |

On the 10,000-line file all three are fast (keystroke about 1 ms, jump to end
under 110 ms); the differences show only at 10 MB.

## Decision

The engine uses TextKit 1 with `allowsNonContiguousLayout` turned on.

- Non-contiguous layout is the only configuration that keeps typing and
  jumping instant in a 10 MB file. Contiguous layout re-lays out everything
  after an edit; TextKit 2 stalls for seconds on jumps and edits at that size.
- TextKit 1 hides Markdown markers per character through the layout manager
  delegate (`shouldGenerateGlyphs`, null glyph properties) without touching the
  text, which is exactly what rich mode needs. TextKit 2 has no public
  per-character equivalent.

## Consequences

- With non-contiguous layout the document height is an estimate that is
  refined while scrolling, so the scroller thumb can shift slightly in very
  large files. It moved far less than with TextKit 2 (165 against 399 changes
  over 400 pages, with no stall). C6 checks this against real use.
- Code must never touch `NSTextView.layoutManager` on a TextKit 2 view: the
  spike found that doing so silently switches the view back to TextKit 1. This
  matters only if a later record moves to TextKit 2.
- Rich mode (workstream D) builds on the layout manager delegate.
