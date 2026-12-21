# Contributing

Thanks for your interest. Brud Text is deliberately small, so please read the
scope before proposing a feature.

## Scope

In scope: plain-text and Markdown editing, the source and rich modes, files and
folders, themes, performance.

Out of scope: plugin systems, extension APIs, language servers, terminals,
sync, collaboration, web views, other platforms.

## How to work

1. Open an issue first for anything bigger than a small fix.
2. Branch from `main`. One change per pull request, in one workstream.
3. Follow [AGENTS.md](../AGENTS.md); the rules apply to people and coding agents alike.
4. Run the checks listed in the workstream brief you are touching.
5. Fill in the pull request template, including what you did and did not check.

## Commits

Small commits, one change each. Use conventional prefixes:
`feat:`, `fix:`, `docs:`, `refactor:`, `test:`, `perf:`, `build:`, `ci:`, `chore:`.
The message says what changed and why.

## Versions

Brud Text follows [Semantic Versioning](https://semver.org/).

- `VERSION` is the only place the version is written. The build reads it
  (through `scripts/bootstrap.sh`), and the build number is the git commit
  count, so a later commit always has a higher build number.
- Before the first public release the version stays below 0.1.0. Each
  roadmap phase gate that passes bumps the patch number: Phase 0 is 0.0.1,
  Phase 1 is 0.0.2, and so on. The Phase 4 release is 0.1.0.
- Every change goes under `## [Unreleased]` in `CHANGELOG.md`.
- `scripts/version.sh bump patch` (or `minor`, `major`) moves the Unreleased
  notes under the new version, commits `VERSION` and `CHANGELOG.md` and adds
  the tag `vX.Y.Z`. It does not push.

## Dependencies

New dependencies need a decision record in `docs/decisions/` with the reason,
what it replaces, its license and its size. GPL and other copyleft dependencies
are not accepted.

## License

By contributing you agree that your contribution is licensed under Apache 2.0.
