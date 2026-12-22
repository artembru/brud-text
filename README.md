<p align="center">
  <img src="docs/brand/logo-b-transparent.png" width="96" alt="Brud Text logo">
</p>

# Brud Text

[![CI](https://github.com/artembru/brud-text/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/artembru/brud-text/actions/workflows/ci.yml)

A light, native macOS editor for notes, prompts and Markdown.

Brud Text opens quickly, stays out of the way and does one unusual thing:
every Markdown file can be switched between a **source mode** (raw text with
syntax colours) and **Live Preview** (headings, lists, checkboxes and images
drawn in place, still editable). The file on disk is always plain Markdown.

<img src="docs/images/live-preview.png" width="700" alt="Live Preview of a Markdown note in a light window: headings, a task list with two of four boxes ticked, and a table">

<img src="docs/images/source-code.png" width="700" alt="A Python file in a dark window, with colours for code, line numbers and the minimap">

<img src="docs/images/folder-sidebar.png" width="700" alt="The same Markdown note as raw text, with the folder sidebar and three open tabs">

> **Status: early release.** Everything listed below is built and in the
> [latest release](https://github.com/artembru/brud-text/releases/latest).
> The [roadmap](docs/roadmap.md) shows what is still open, and the
> [changelog](CHANGELOG.md) what each version added.

## Features

- **Live Preview.** One switch shows the same Markdown file as raw text or
  formatted, with headings, clickable checkboxes, local images and tables. Both
  views are editable.
- **Syntax highlighting** for Markdown, Swift, Python, JavaScript, TypeScript,
  HTML, CSS, JSON, YAML, TOML, LaTeX and shell scripts, and for code blocks
  inside Markdown. A switch in the title bar (⌃⌘C) turns the colours on or off.
- **Fast editing.** A `/` menu for inserting blocks, drag handles for moving
  them, multiple cursors, and line and formatting commands.
- **Files.** Tabs, a folder sidebar and Quick Open. Open tabs and unsaved text
  come back at the next launch.
- **Finder preview.** Press Space on a Markdown or code file to see it formatted,
  with code always in colour.
- **Export** to PDF, Word, RTF and HTML.

## Principles

- **Native.** Swift and AppKit. No web view, no JavaScript, no bundled runtime.
- **Light.** Small download, fast launch, low memory. The budgets are in
  [docs/architecture/overview.md](docs/architecture/overview.md). CI reports the
  editor's speed on every push, and the limits are checked on a reference Mac
  before each release.
- **Plain files.** Your text is never converted, wrapped or locked in.
- **Minimal.** No plugin system, no accounts, no network calls except the update check.

## How this was built

I defined the product, set the constraints and coding standards, chose between
the technical options, tested the builds and approved each release. Most of the
code was written by Claude, an AI coding agent, under that direction.

## Install

Needs macOS 15 or later. Paste this into Terminal:

```bash
curl -fsSL https://raw.githubusercontent.com/artembru/brud-text/main/scripts/install.sh | bash
```

It downloads the latest release into Applications and opens it. Run it again
to update. Versions 0.1.0 and 0.1.1 did not open; if you have one of them, run
the same line to replace it.

Or download the `.dmg` from the
[Releases page](https://github.com/artembru/brud-text/releases) and drag Brud
Text to Applications, then open it once: Finder previews start after the first
open, also when you replace an older copy by hand. The app isn't notarized yet,
so the first time macOS says it can't check it: open System Settings ▸ Privacy &
Security and click Open Anyway.

To make it the app for text and code files, choose Brud Text ▸ Make Default for
Text and Code Files… and pick the groups you want. macOS asks you to confirm
each type. HTML, SVG, CSV, `.ts` and scripts that run when opened stay with their
own apps. Go, Rust and a few others have no file type in macOS; set those in
Finder with Get Info ▸ Open with ▸ Change All, which also undoes any of this.

## Build from source

Needs macOS 15 or later, Xcode 16 or later and three tools from Homebrew:

```bash
brew install xcodegen swiftlint swiftformat
```

| Command | What it does |
| --- | --- |
| `scripts/bootstrap.sh` | Generates the Xcode project from `project.yml` and builds the app |
| `scripts/run.sh` | Builds and opens the app |
| `scripts/test.sh` | Runs the unit tests of every package and the app tests |
| `scripts/make-dmg.sh` | Packs the app into a disk image with a drag-to-Applications window (part of `scripts/release.sh`) |
| `scripts/check-launch.sh` | Checks that a built app opens (part of `scripts/release.sh`) |
| `scripts/check-preview.sh` | Checks that the first open turns on its Finder preview, which shows YAML and code in colour (part of `scripts/release.sh`) |
| `scripts/lint.sh` | Runs SwiftLint and the SwiftFormat check |
| `scripts/make-fixtures.sh` | Generates the large benchmark files |
| `scripts/benchmark.sh` | Measures the editor against the performance budgets |
| `scripts/version.sh` | Prints the version, or bumps it and tags the release (see CONTRIBUTING) |

These builds are a separate app, **Brud Text Dev**. It keeps its own tabs and
settings, never checks for updates, and isn't offered for files in Finder, so it
can sit beside the released app. It leaves out the Finder preview; to try that,
make a Release build with `scripts/release.sh`.

The Xcode project is generated, not committed: run `scripts/bootstrap.sh`
after pulling changes to `project.yml`, then open `BrudText.xcodeproj` if you
prefer Xcode.

## Documentation

| Document | Purpose |
| --- | --- |
| [docs/architecture/overview.md](docs/architecture/overview.md) | How the app is put together, and the performance budgets |
| [docs/architecture/editor-api.md](docs/architecture/editor-api.md) | The contract between the editor packages and the rest of the app |
| [docs/decisions/](docs/decisions/) | Dated records of architecture decisions |
| [docs/workstreams/](docs/workstreams/) | One brief per workstream |
| [docs/roadmap.md](docs/roadmap.md) | Phases, gates and the task queue per workstream |
| [AGENTS.md](AGENTS.md) | Coding rules for everyone working on the code, people and coding agents |
| [.github/CONTRIBUTING.md](.github/CONTRIBUTING.md) | How to contribute |
| [.github/SECURITY.md](.github/SECURITY.md) | How to report a security problem |
| [docs/THIRD_PARTY_LICENSES.md](docs/THIRD_PARTY_LICENSES.md) | Open-source parts and their licenses |

## License

Apache License 2.0. See [LICENSE](LICENSE) and [NOTICE](NOTICE).
The Brud name and the B logo are not covered by the license; see
[docs/brand/README.md](docs/brand/README.md).
