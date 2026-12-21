# AGENTS.md

Rules for every coding session in this repository. Part 1 is specific to Brud
Text and wins where the two parts differ. Part 2 is the owner's general coding
standards.

## Part 1: Brud Text project rules

### What this project is

Brud Text is a light, native macOS editor for notes, prompts and Markdown, with
a source mode and a rich mode over the same plain text. Read
`docs/architecture/overview.md` before your first change.

### Start of every session

1. Read this file, `docs/architecture/overview.md` and the brief for your
   workstream in `docs/workstreams/`.
2. Take the next open task for your workstream from `docs/roadmap.md`.
3. For anything bigger than a small fix, post a short plan (what changes, which
   files) and wait for a yes.
4. Work on a branch named `<workstream-letter>/<short-task-name>`, for example
   `c/line-numbers`. Open one pull request per task.
5. Tick the task in `docs/roadmap.md` in the same pull request.

### Hard rules

- **Native only.** Swift and AppKit. No web views, no JavaScript, no embedded
  interpreters. SwiftUI is allowed only in the settings window.
- **No extensibility.** No plugin system, no extension API, no scripting hooks.
- **No network.** The only network call the app may make is the update check.
- **Plain files are the truth.** The text storage holds the raw file content.
  Rich mode changes drawing only and never edits text the user did not edit.
- **Describe the product on its own terms.** No file in this repository names
  or compares against a commercial editor.
- **Light is a requirement.** The budgets in `docs/architecture/overview.md` are
  measured in CI (report only: shared runners are much slower) and enforced on
  the reference Mac with `scripts/benchmark.sh` before each release. A change
  that breaks a budget there is not done.
- **No copyleft.** GPL, LGPL and AGPL dependencies or copied code are not
  accepted. Reused permissive code keeps its notice and is listed in
  `docs/THIRD_PARTY_LICENSES.md`.

### Structure

| Location | Holds | Owner workstream |
| --- | --- | --- |
| `App/` | Thin AppKit layer: app delegate, menus, windows, tabs, settings | B, F |
| `Packages/EditorKit/` | Text view, `EditorEngine` protocol, highlighting, find | C |
| `Packages/MarkdownKit/` | Markdown syntax mapping and rich-mode layout | D |
| `Packages/WorkspaceKit/` | Documents, file tree, file watching, quick open, session | E |
| `Packages/ThemeKit/` | Colours, fonts, themes | F |
| `Core/` | `BrudCore.framework`: the packages and grammars, once, for the app and the Finder preview | A |
| `Fixtures/` | Sample and large files for tests and benchmarks | A |
| `scripts/`, `.github/` | Build, release and CI | A, G |
| `docs/` | Architecture, decisions, briefs, roadmap | all |

- Text-system types (`NSTextView`, `NSLayoutManager`, `NSTextStorage` and their
  TextKit 2 equivalents) stay inside `EditorKit` and `MarkdownKit`. Other code
  uses the `EditorEngine` protocol.
- Logic lives in packages with unit tests. The app target stays thin.
- A change to a package's public API updates `docs/architecture/editor-api.md`
  in the same pull request.
- Stay inside your workstream's directories. If a task needs a change in
  another workstream's area, say so in the plan before touching it.

### Swift conventions

- Swift 6 language mode with strict concurrency. UI code is `@MainActor`.
- SwiftLint and SwiftFormat must pass with the repository configuration.
- No force unwraps, force casts or `try!` outside tests.
- Errors are typed and surfaced to the user with a clear message; file
  operations never fail silently.
- User-visible strings go through the string catalog, even while English is the
  only language.
- Settings keys and other constants live in one place per package, not as
  scattered literals.

### How the general standards map to this project

- **Database.** There is no database. The equivalent rules apply to persisted
  state (session file, settings): one access layer in `WorkspaceKit`, a version
  number in every stored format, and a tested migration for every format change.
- **Secrets.** Signing and notarization credentials exist only as environment
  variables and repository secrets. Keys are listed in `.env.example`.
- **Destructive changes.** Anything that can lose a user's text (save, autosave,
  reload from disk, session restore) needs tests before it merges.

### Definition of done

- The build, linter, formatter and tests pass.
- The feature was tried in the running app.
- The pull request says plainly what was and was not checked.
- Docs and the roadmap are updated.

## Part 2: Owner's coding standards

How to build and change code in Artem's projects. A project's own AGENTS.md wins where it differs.

### Before writing code
- **Read first:** the project's README, AGENTS.md and the code around the change. Follow the patterns already there (structure, naming, libraries) instead of adding a second way of doing the same thing.
- **Plan anything bigger than a small fix:** say in a few lines what you'll change, which files, and any database change, then wait for a yes.
- **No new dependency** without saying why and what it replaces. Prefer what the project or the platform already has.

### Project structure
- **One clear place for each thing:** UI, business logic, data access, config and scripts each live in their own folder. Don't mix database queries into UI components.
- **Small files and functions** with one job each. Split a file once it grows past ~300 lines or does two things.
- **No dead code:** delete unused files, functions, flags and commented-out blocks rather than leaving them "just in case" (git keeps history).
- **No copy-paste:** the second time logic repeats, make it a shared function.
- **Config in one place:** constants and settings in a config file or env vars, not scattered literals.

### Naming and readability
- Names say what something is or does (`unpaidInvoices`, `sendReminderEmail`), not `data`, `tmp`, `handle2`.
- Same concept, same name everywhere: in the database, the API and the UI.
- Comments explain **why**, not what. Keep them true when the code changes.

### Database
- **Every schema change is a migration** checked into the repo (never edit the live database by hand). Migrations are additive and reversible where possible.
- **Design:** one table per concept, a primary key on every table, foreign keys for relations, no duplicated data (store it once and join). Use proper types (dates as dates, money as integer cents or decimal) and `NOT NULL` with defaults where a value is required.
- **Names:** snake_case, plural table names (`invoices`), `created_at` / `updated_at` on every table.
- **Indexes** on columns used for lookups and joins.
- **Access:** all queries go through one data layer; parameterised queries only, never string-built SQL.
- **Before a destructive change** (drop, rename, delete data): say exactly what is affected and get a yes. Back up production data first.

### Secrets and accounts
- Secrets only in `.env` (gitignored), with every key listed in `.env.example` without values. Never in code, logs, commits or chat.
- Use the account that belongs to the project folder (see the Accounts block in its local, untracked notes).

### Errors and input
- Validate input at the edges (forms, API routes, external data). Fail with a clear message; never swallow errors silently.
- Log enough to debug (what failed, with which id), never personal data or secrets.

### Tests and checks
- A change is done when it's been **run and checked**: the build passes, the linter/type checker passes, and the feature was tried (test, script or the running app).
- Add or update tests for logic that matters (money, permissions, data changes). Fix a bug with a test that shows it first, when practical.
- Say plainly what was and wasn't checked.

### Git
- Small commits, one change each, with a message saying what and why.
- Work on a branch for anything non-trivial; `main` stays deployable.
- Never commit secrets, build output, data dumps or large generated files.
- Ask before pushing, merging, deleting branches or anything that deploys.

### Keeping it tidy
- Leave the code a bit cleaner than you found it, but keep clean-ups separate from feature changes (or clearly listed).
- Update the README / AGENTS.md when you change how the project is set up, run or deployed.
