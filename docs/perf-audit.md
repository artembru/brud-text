# Performance audit, 2026-12-21

Audit only; no code was changed. Measured on an Apple M2 (8 cores, 16 GB),
macOS 27.3, against a universal Release build of commit `d952852` made in a
scratch folder. The Mac was in normal use (load average 3 to 5, one system
process holding a core), so times are slightly pessimistic; every number was
repeated and the spread was small.

## Measured against the budgets

| Measure | Budget | Measured | Verdict |
| --- | --- | --- | --- |
| Download size (DMG, zlib) | under 15 MB | 12.8 MB (10.2 MB with LZMA) | Pass, 2 MB of room |
| Installed size | none set | 98 MB (two 50 MB binaries) | Heavy for the product |
| Launch to an empty window | under 0.3 s | 0.39 s median of 10 (0.37 to 0.44) | **Fail** |
| Launch into a small Markdown file | none set | 0.49 s | Slower than the budget implies |
| Launch into the 10,000-line Markdown file | none set | 0.66 s | Slow |
| Launch into the 10 MB file | under 1 s | 0.53 s | Pass |
| Memory, one empty document | under 80 MB | 29 MB | Pass |
| Memory, one small Markdown file | none set | 45 MB | Fine |
| Memory, 8 small Markdown tabs (36 KB of text) | none set | 200 MB, about 22 MB per tab | **Problem** |
| Memory, 10 MB file | none set | 105 MB | Fine |
| Open 10 MB to first screen (benchmark) | under 1000 ms | 146 to 160 ms | Pass |
| Jump to end of 10 MB | under 250 ms | 55 to 62 ms | Pass |
| Keystroke p95, 10 MB | under 16 ms | 10 to 11 ms | Pass |
| Keystroke p95, 10k lines, source | under 16 ms | 8 to 10.5 ms | Pass |
| Keystroke p95, 10k lines, rich | under 16 ms | 9 to 10 ms | Pass |
| Page down p95, 10k lines, source | under 16 ms | 27 to 29.5 ms | **Fail** |
| Page down p95, 10k lines, rich | under 16 ms | 26 to 27.5 ms | **Fail** |
| Idle CPU | 0% | 0.0% (0.4% once) | Pass |

Notes on method:

- Launch time is from `open` until the window is on screen, launched in the
  background. A bare one-window AppKit app with a text view measured the same
  way takes 0.26 s on this Mac, so the system floor uses most of the 0.3 s
  budget and Brud Text adds about 0.13 s on top.
- Memory is the physical footprint reported by `footprint`, four seconds
  after launch.
- Frame times come from `EditorBenchmarks` (three runs). It draws into an
  off-screen window, so it measures main-thread work per step, not real
  display frames. The page-down failure is steady across runs, so it is a
  regression and not machine noise: `overview.md` records under 5 ms earlier
  the same day, before the minimap and code-fence highlighting landed.

## Where the time and space go

**Size.** Each binary is 25.8 MB per architecture, and 22.5 MB of that is
grammar tables. The SQL grammar alone is about 13.5 MB per architecture (55%
of the binary), Swift 4.2 MB, TypeScript, TSX and Bash about 1.4 MB each. The
app's own code plus the parser runtime is under 2 MB. The Finder preview
extension links a second full copy. Compressed: one universal binary is about
6 MB of the DMG, the extension copy another 6 MB, SQL about 1.9 MB per copy.
Stripping symbols saves only about 0.15 MB per binary.

**Launch (sampled).** Of roughly 130 ms above the system floor:

- about 45 ms: `TabStripView.observeTabGroup()` asks for `window.tabGroup`,
  which makes AppKit build the whole tab machinery for a single window;
- about 35 ms: `SyntaxHighlighter.init` compiles the two Markdown query sets
  from scratch (`GrammarLoader.markdown()`), even for an empty note;
- about 20 ms: installing the empty toolbar resizes and re-lays out the window;
- about 20 ms: `TextViewEngine.init`; the rest is menus and the split view.

**Opening a Markdown file.** On top of launch: the whole file is parsed on
the main thread before the window shows (about 40 ms for 155 KB), the
language is set twice (`fileURL` setter and `makeWindowControllers`), the
minimap draws its first chunks (about 45 ms), and the first code fence of
each language compiles that grammar's highlight query on the main thread
(about 100 ms for one of the large grammars) right after the window appears.

**Nothing is cached between documents.** `GrammarLoader.markdown()` and
`CodeGrammar.configuration(for:)` build new queries for every document, and
`SyntaxHighlighter.fenceParsers` is per document. Every new tab pays the
35 ms and every document pays the 100 ms per fence language again, plus a few
megabytes of heap each.

**Scrolling.** In source mode about two thirds of page-down time is
`MinimapView.draw`: `EditorContainerView.layout()` calls
`minimap.invalidate()`, which throws away every rendered chunk, so chunks are
re-rendered (and re-highlighted) far more often than the text changes. In
rich mode `RichStyler.style` edits text-storage attributes on every scroll
step, which makes the layout manager resize the text view and lay out the
visible range a second time (about 40% of the step). The rich glyph delegate
also runs in source mode.

**Memory per tab.** Each tab is a full window. Hidden tabs keep their backing
surfaces and layers: with 8 tabs, 79 MB is IOSurface, 38 MB CoreAnimation and
44 MB heap. That is about 22 MB per tab regardless of file size.

**Found in passing (correctness).** Opening a file that is also in the saved
session while the app is not running gives two tabs of the same file, each
with its own text storage: session restore does not check for a document the
launch already opened. Two editable copies of one file can lose edits.

## Fix plan, in priority order

| # | Fix | Expected gain | Effort |
| --- | --- | --- | --- |
| 1 | Cache compiled grammars and queries once per process (Markdown block and inline configurations, and one per code language), shared by all documents and fence parsers | About 35 ms off every new tab and off launch into Markdown; removes the repeated 100 ms stall per fence language; a few MB less heap per tab | Small (half a day). `GrammarLoader`, `CodeGrammar`, `SyntaxHighlighter` |
| 2 | Stop the minimap re-rendering on scroll: do not call `minimap.invalidate()` from `layout()` unless the width changed; invalidate only chunks touched by an edit; reuse the visible-range highlight instead of a second query | Source-mode page down back under 16 ms (expect about 8 to 10 ms) | Small. `MinimapView.swift` |
| 3 | Rich mode: restyle only ranges not yet styled (keep a styled-range set, reset on edit and theme change) instead of on every scroll step; batch attribute changes so layout runs once | Rich page down under 16 ms (expect about 10 to 12 ms); smoother trackpad scrolling | Medium (1 to 2 days, needs care with reveal-on-edit lines). `RichModeController`, `RichStyler` |
| 4 | Launch: do not touch `window.tabGroup` until a second tab exists (observe `tabbedWindows` or the tab notification instead); create the highlighter after the first frame for an empty note; set the language once | Launch about 0.39 s to about 0.30 to 0.32 s. With the 0.26 s floor the budget is only just reachable; see the open question | Small to medium. `TabStripView`, `EditorWindowController`, `TextDocument` |
| 5 | Compile fence-language queries off the main thread (or after first paint), then recolour | Removes the visible 100 ms hitch on first open of a document with code blocks, even before fix 1's cache is warm | Small once fix 1 exists |
| 6 | Memory per tab: build a restored tab's editor only when the tab is first shown, and release the content layers of hidden tab windows | 8 tabs from about 200 MB to about 60 to 80 MB; faster session restore | Medium (2 to 3 days; touches session restore, which needs tests first) |
| 7 | Session restore: skip a saved document whose file is already open (and select it) | Fixes the duplicate-tab bug | Small, with a test |
| 8 | Size: share one copy of EditorKit and the grammars between the app and the preview as an embedded framework (roadmap P19) | DMG 12.8 MB to about 6.7 MB; installed 98 MB to about 50 MB | Medium (1 to 2 days; packaging and signing) |
| 9 | Size: decide whether SQL highlighting is worth 13.5 MB per architecture. Options: drop it, or swap to a smaller grammar | Another 1.9 MB off the DMG per copy and 27 MB off the installed size; with fix 8, installed about 23 MB | Small, but it is a product decision (decision 0007) |
| 10 | Size: build the DMG with LZMA (`ULMO`) and strip symbols in Release | 12.8 MB to 10.2 MB today, with no code change | Tiny, in the release script |
| 11 | Parse large Markdown files off the main thread (the 5,000,000-unit limit currently hides this; a 2 MB file would block for about 0.5 s) | Keeps opening mid-size files instant | Medium; do after 1 to 5 |
| 12 | Add to `EditorBenchmarks` and CI: launch time, footprint with 1 and 8 tabs, and a real minimap-on page-down case; record the build thread's numbers after each fix | Stops these regressing silently | Small |

Suggested order for the build thread: 1, 2, 7, 4, 5 (quick, low risk), then 3
and 6, then 8 to 10 before release, 11 and 12 alongside.

## Open questions for the owner

- **Launch budget.** A bare AppKit window takes 0.26 s here, so "under 0.3 s"
  leaves 40 ms for the whole app. Fix 4 should land at about 0.30 to 0.32 s.
  Either accept "under 0.35 s" or measure the budget differently (process
  start to window, which excludes about 50 ms of system launch overhead).
- **SQL grammar.** Keep, drop or replace (fix 9).

## What was not checked

- A true cold launch after a restart (everything here is a warm launch).
- An Intel Mac; real display frame pacing with a trackpad (the benchmark
  measures main-thread time per step off screen).
- The Finder preview's own launch time and memory.
- Energy use over a long idle period (CPU was 0% over 5-second windows).

## Results after the fixes, 2026-12-21

Same Mac and method; the Mac was busy throughout (load average 3 to 10).

| Measure | Budget | Before | After |
| --- | --- | --- | --- |
| Download size (DMG, zlib) | under 15 MB | 12.8 MB | 4.0 MB (2.5 MB with LZMA) |
| Installed size, universal | none set | 98 MB | 23 MB |
| Launch to an empty window | under 0.35 s (was 0.3 s) | 0.39 s | about 0.34 s |
| Launch into a small Markdown file | none set | 0.49 s | about 0.40 to 0.49 s |
| Memory, 8 small Markdown tabs | none set | 200 MB | 81 MB |
| Page down p95, 10k lines, source | under 16 ms | 27 to 29.5 ms | 9 to 13 ms |
| Page down p95, 10k lines, rich | under 16 ms | 26 to 27.5 ms | 10.5 to 14 ms |
| Keystroke p95, all cases | under 16 ms | 8 to 11 ms | 5.5 to 9 ms |

What was done, by fix number: 1 (grammar cache), 2 (minimap keeps its
chunks; colours in slices, drawing off the main thread, 12 chunks kept; the
rich glyph hook no longer works per character, which was most of the
source-mode cost), 3 (rich mode styles only what scrolls in), 5 (fence
languages compile in the background), 7 (no duplicate tab on restore),
8 (`BrudCore.framework`), 9 (SQL dropped, owner's decision), 10 (Release
stripped; LZMA is noted on release task G1).

Not done:

- 4: not touching the tab group for a single window made no measurable
  difference, so it was undone; the rest of launch is system work (the text
  input system alone takes about 20 ms).
- 6: building hidden tabs lazily. Memory per tab fell from about 22 MB to
  about 6 MB without it; lazy tabs would touch session restore for perhaps
  30 MB more with 8 tabs. Left in the backlog.
- 11 and 12: parsing large Markdown off the main thread, and launch and
  memory benchmarks in CI.

## Code files, 2026-12-22

`scripts/benchmark.sh` now covers JavaScript and Python too. Handing the text
to the parser without a slow string copy brought typing under the budget, with
syntax colours on. Keystroke p95 in a 10,000-line file, budget 16 ms:

| Language | Before | After |
| --- | --- | --- |
| JavaScript | 16.5 ms | 10.9 ms |
| Python | 18.4 ms | 14.0 ms |
| Swift | 23.4 to 25.1 ms | 19.9 ms, **over**: the grammar's own parsing (roadmap C9) |
