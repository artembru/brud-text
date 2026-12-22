# 0007: Grammars for eleven more languages

- Status: accepted
- Date: 2026-12-21
- Roadmap C7; the owner moved it into v0.1 on 2026-12-21.

## Context

v0.1 highlights JSON, HTML, TOML, CSS, YAML, JavaScript, TypeScript (and TSX),
Python, Shell, Swift and SQL besides Markdown. The research brief suggested
copying the grammars into the repository because some of their packages name
the runtime under its old address (`ChimeHQ/SwiftTreeSitter`). That would add
about 45 MB of generated C to the repository.

## Decision

Depend on each grammar's own Swift package, pinned exactly in
`Packages/EditorKit/Package.swift`:

| Grammar | Pin | Note |
| --- | --- | --- |
| json | 0.24.8 | |
| html | 0.23.2 | |
| toml | 0.7.0 | |
| css | 0.23.2 | |
| yaml | 0.7.0 | |
| javascript | 0.23.1 | |
| python | 0.23.6 | |
| typescript | 0.23.2 | |
| bash | 0.25.1 | |
| swift | 82bb3a5 | |
| sql | df94628 | |

- A test package showed the old address is used only by those grammars' test
  targets, so Swift Package Manager never resolves a second runtime. No
  copying is needed.
- JavaScript 0.25, Python 0.25, YAML 0.7.2 and CSS 0.25 add their scanner only
  when a file check passes, and the check runs from the wrong folder when the
  grammar is a dependency (link errors). The newest releases that list the
  scanner directly are used instead.
- Swift and SQL publish their generated parsers only on a release tag
  (`0.7.4-with-generated-files`) and the `gh-pages` branch, so both are
  pinned by commit.
- TypeScript and TSX highlight with JavaScript's queries followed by their
  own, as the grammar intends.
- Grammars load on first use, not at launch.

## Consequences

Release build, universal (arm64 and x86_64), measured with `hdiutil` (UDZO):

| Languages | App | Disk image |
| --- | --- | --- |
| Markdown only | 8.1 MB | 2.6 MB |
| + JSON, HTML, TOML, CSS, YAML, JavaScript, Python | 10 MB | 3.1 MB |
| + TypeScript, TSX, Shell, Swift | 27 MB | 5.0 MB |
| + SQL | 52 MB | 8.1 MB |

The download stays under the 15 MB budget. SQL is the single largest cost
(about 3 MB of the image); it is the first candidate to drop if the budget
gets tight. Highlighting in the grey-only theme: comments, punctuation and
markers recede (ink3); strings, numbers and literals take ink2; keywords and
names keep the text colour. (Replaced by colours: decision 0012.)

## Update, 2026-12-21: SQL dropped

The performance audit (`docs/perf-audit.md`) found the SQL grammar was 13.5 MB
of each 25.8 MB binary per architecture, and the Finder preview carried a
second copy. The owner chose to drop it. `.sql` files open as plain text, and
the Finder preview of SQL stays with macOS.
