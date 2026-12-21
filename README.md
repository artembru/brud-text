<p align="center">
  <img src="docs/brand/logo-b-transparent.png" width="96" alt="Brud Text logo">
</p>

# Brud Text

A light, native macOS editor for notes, prompts and Markdown.

Brud Text opens instantly, stays out of the way and does one unusual thing:
every Markdown file can be switched between a **source mode** (raw text with
syntax colours) and **Live Preview** (headings, lists, checkboxes and images
drawn in place, still editable). The file on disk is always plain Markdown.

> **Status: early development.** A plain-text editor window opens, edits and
> saves files. Highlighting, Live Preview and the rest follow the
> [roadmap](docs/roadmap.md).

## Principles

- **Native.** Swift and AppKit. No web view, no JavaScript, no bundled runtime.
- **Light.** Small download, fast launch, low memory. The budgets are in
  [docs/architecture/overview.md](docs/architecture/overview.md) and are enforced in CI.
- **Plain files.** Your text is never converted, wrapped or locked in.
- **Minimal.** No plugin system, no accounts, no network calls except the update check.

## Install

Needs macOS 15 or later. Paste this into Terminal:

```bash
curl -fsSL https://raw.githubusercontent.com/artembru/brud-text/main/scripts/install.sh | bash
```

It downloads the latest release into Applications and opens it. Run it again
to update.

Or download the `.dmg` from the
[Releases page](https://github.com/artembru/brud-text/releases) and drag Brud
Text to Applications. The app isn't notarized yet, so the first time macOS
says it can't check it: open System Settings ▸ Privacy & Security and click
Open Anyway.

To make it the app for Markdown files, choose Brud Text ▸ Make Default for
Markdown Files. The Finder preview (Space on a Markdown or code file) works
once the app has been opened.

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
| `scripts/lint.sh` | Runs SwiftLint and the SwiftFormat check |
| `scripts/make-fixtures.sh` | Generates the large benchmark files |
| `scripts/benchmark.sh` | Measures the editor against the performance budgets |
| `scripts/version.sh` | Prints the version, or bumps it and tags the release (see CONTRIBUTING) |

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
