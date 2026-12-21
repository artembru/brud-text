# Workstream A: Foundation and CI

## Mission

Give every other workstream a repo that builds, lints and tests with one command, locally and in CI.

## Owns

- Root configuration: `project.yml` (XcodeGen), `.swiftlint.yml`, `.swiftformat`, `.gitignore`
- `scripts/bootstrap.sh` and other developer scripts
- `.github/workflows/ci.yml`, issue templates
- `Fixtures/`: sample Markdown files and large files for benchmarks
- Package skeletons under `Packages/` (empty targets with one passing test each)

## Scope

- One command to set up and build: `scripts/bootstrap.sh`.
- CI on every pull request: lint, format check, package tests, debug app build.
- A benchmark job that runs the performance budgets from the architecture overview once code exists to measure.
- README build instructions.

## Definition of done for every task

- Build, SwiftLint, SwiftFormat and tests pass.
- The change was tried in the running app (or, for CI and release tasks, in a real workflow run).
- `docs/roadmap.md` is ticked and affected docs are updated in the same pull request.
- CI finishes in under ten minutes.

## Out of scope

- App features of any kind.
- Signing, notarization and release (workstream G).

## How to start a session

Read `CLAUDE.md`, `docs/architecture/overview.md` and this brief. Take the
next open task under this workstream in `docs/roadmap.md`. Post a short plan
and wait for a yes before coding anything bigger than a small fix.
