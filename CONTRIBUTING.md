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
3. Follow [CLAUDE.md](CLAUDE.md); the rules apply to people as well as AI sessions.
4. Run the checks listed in the workstream brief you are touching.
5. Fill in the pull request template, including what you did and did not check.

## Commits

Small commits, one change each. Use conventional prefixes:
`feat:`, `fix:`, `docs:`, `refactor:`, `test:`, `perf:`, `build:`, `ci:`, `chore:`.
The message says what changed and why.

## Dependencies

New dependencies need a decision record in `docs/decisions/` with the reason,
what it replaces, its license and its size. GPL and other copyleft dependencies
are not accepted.

## License

By contributing you agree that your contribution is licensed under Apache 2.0.
