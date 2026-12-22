# Roadmap

Five phases, each closed by a gate that can be checked by running the app.
Tasks are grouped by workstream and taken in order. Tick a task in the pull
request that completes it.

## Phase 0: Foundation

Gate: CI is green, an empty window shows a text view, and decision 0003 is resolved.

- [x] A1. XcodeGen project, package skeletons, lint and format configuration, `scripts/bootstrap.sh`
- [x] A2. `ci.yml`: lint, format check, package tests, debug build
- [x] A3. Fixtures: Markdown samples for every block type, a 10,000-line file, a 10 MB file
- [x] C1. Spike: TextKit 1 against TextKit 2; record the result
- [ ] D1. Spike: parser comparison and evaluation of existing open-source rich-mode code; record the result (tree-sitter-markdown in use for highlighting, decision 0005; conformance and marker checks for rich mode still open)
- [x] C2. `EditorEngine` protocol v1 and `editor-api.md` with real signatures
- [x] B1. App lifecycle and one window hosting the engine's view

## Phase 1: Source editor

Gate: usable as a daily plain-text editor; a 10 MB file opens without stalling; budgets measured.

- [x] B2. Document lifecycle: new, open, save, save as, close
- [x] B3. Native tabs and the full main menu
- [x] C3. tree-sitter highlighting for Markdown and plain text
- [x] C4. Line numbers, current-line highlight, soft wrap, indentation
- [x] C5. Find and replace (system find bar; regular expressions are out of scope for v0.1)
- [x] C6. Large-file behaviour and the benchmark suite
- [x] C7. Highlighting for JSON, YAML and the fixed language set: Swift, Python, JavaScript and TypeScript, HTML, CSS, Shell, TOML (SQL was added, then dropped for size at the owner's request, 2026-12-21)
- [x] F1. ThemeKit tokens, light and dark themes for interface and source mode
- [x] A4. Benchmark job in CI against the performance budgets

## Phase 2: Workspace

Gate: quitting and relaunching restores every open tab and unsaved buffer.

- [x] E1. Document model with encoding and line-ending detection
- [x] E2. Autosave and recovery
- [x] E3. Session restore
- [x] B4. Markdown document type, imported type declaration, "Make Default for Markdown Files" command (first-launch question and Settings button arrive with F3)
- [x] Q1. Spike: an ad-hoc signed Quick Look preview extension loads (decision 0006; second Mac still to check)
- [x] E4. Folder sidebar with file watching and external-change handling (one folder shared by every window)
- [x] E5. Quick open

## Phase 3: Rich mode

Gate: switching modes keeps cursor and scroll position and never changes the file.

- [x] D2. Syntax mapping and marker hiding
- [x] D3. Headings, emphasis, links
- [x] D4. Lists, task lists with clickable checkboxes, quotes
- [x] D5. Code blocks and inline code
- [x] D6. Images (local files and relative paths only; no network)
- [x] D7. Tables as aligned monospace text
- [x] D8. Mode switch command, state kept across the switch, round-trip tests
- [x] F2. Rich-mode typography in both themes
- [x] D9-QL. `MarkdownKit.renderPreview` entry point with no app dependencies, for the Quick Look preview

## Phase 3b: Editing features for v0.1

Moved into v0.1 at the owner's request (2026-12-21).

- [x] D10. Slash menu for inserting blocks
- [x] D11. Block drag handles
- [x] C8. Multi-cursor editing

## Phase 4: Polish and release

Gate: a notarized v0.1.0 DMG is published and installs on a fresh Mac without warnings.

Design checklist for the gate (from the gap analysis):

- [x] Nothing animates on a keyboard-triggered or high-frequency action. The only animation is the sidebar opening with a folder, and it is skipped under Reduce Motion.
- [ ] Reduce Motion, Increase Contrast and Reduce Transparency each tested.
- [x] Every clickable glyph has a hit area of at least 24 by 24 points. Checkboxes now get 24 points; tab, mode and drag-handle targets were already 24 or more.
- [ ] Every state in the list above has been seen on screen.
- [ ] All layout values come from the spacing scale; all colours and fonts from `ThemeKit`.
- [ ] Rich mode line length is 45 to 75 characters at the default window size.
- [ ] Every button and error message reviewed against the wording rule.
- [x] Every mouse-only action has a menu command. Checkbox, drag handle, tabs, mode toggle and sidebar actions all have one.
- [ ] Full keyboard access and VoiceOver pass through the main flows.

- [x] F3. Settings window
- [x] Q2. Quick Look preview extension (Space in Finder); signing order goes into the release script with G1, the Settings button with F3
- [ ] F4. App icon and final window chrome (icon, title bar and tab strip done)
### v0.1 backlog from the gap analysis (2026-12-21)

- [x] P1. Smart quotes, smart dashes and automatic text replacement off by default, with toggles (already off by the plain-files rule; the toggles are missing)
- [x] P2. Spell check and grammar toggles; spelling on by default in Markdown and plain text, off in code
- [x] P3. Save automatically toggle
- [x] P4. Font family pickers for source and rich mode, plus line height and content width
- [x] P5. Zoom In, Zoom Out, Actual Size (Command plus, minus, zero)
- [x] P6. Word, character and line count, with selection count
- [x] P7. A quiet status line: counts, line and column, language, encoding, line endings; can be hidden
- [x] P8. Sidebar file operations: new file, new folder, rename, move to Trash, reveal in Finder, copy path
- [x] P9. Open Recent menu and reopening the last session (Open Recent and session restore exist) (checked: Open Recent and session restore work)
- [x] P10. Markdown formatting commands: bold, italic, link, inline code, toggle checkbox, heading level up and down (heading levels as Heading 1 to 6 and Body Text, ⌥⌘1 to ⌥⌘6 and ⌥⌘0)
- [x] P11. Line commands: comment toggle, duplicate line, move line up and down, indent and outdent selection, go to line
- [x] P12. Auto-indent on Return and auto-close of brackets and quotes, each with a toggle (auto-indent exists; auto-close and toggles to add)
- [x] P13. Language, encoding and line-ending choice per document, and Reopen with Encoding
- [x] P14. Acknowledgements window listing third-party licenses, and an About panel with version and build
- [x] P15. Update check: at launch the app asks GitHub for the latest release and offers Update Now (runs the install script), Later, Skip This Version and What's New; Check for Updates… in the app menu; a Settings toggle. No auto-updater.
- [x] P16. Help menu: keyboard shortcuts list, link to the README, Report an Issue (Keyboard Shortcuts is generated from the menus; GitHub page; Report an Issue; Acknowledgements moved here)
- [x] P17. Print (File ▸ Print, ⇧⌘P; ⌘P stays Quick Open) and Export As PDF, Word, RTF and HTML
- [x] P18. Show invisible characters toggle
- [x] P19. Share one copy of the grammars between the app and the Finder preview (a shared framework); the preview's own copy takes the download from 8 MB to 14 MB of the 15 MB budget (done: `BrudCore.framework`, app 22 MB to 12 MB per architecture)
- [x] P20. ~~Finder preview of SQL files~~: SQL highlighting was dropped (decision 0007, 2026-12-21), so macOS's own preview stays
- [x] P21. One running copy at a time: a second copy (another build with the same bundle id) shares the session folder, so whichever saves last overwrites the other's tabs. Detect it at launch and hand over to the running copy (a second copy hands its files to the running one and quits without touching the session)

### v0.1.2

- [x] P22. LaTeX: suggested by Finder for `.tex`, `.ltx`, `.sty` and `.cls`, highlighting (decision 0008), `%` comments and the Finder preview
- [x] P23. A draft that can't be read at launch is kept and reported, never deleted
- [x] P24. After an install from the disk image, offer once to move it to the Trash (decision 0010)
- [x] P25. Make Default for Text and Code Files…, by group, in place of the Markdown-only command (decision 0011)
- [x] P26. Colours for code in every highlighted language, with a Syntax Colors switch in the title bar and the View menu (decision 0012)
- [x] P28. The Finder preview shows code in colour and stays fast on large files (decision 0006)
- [x] P27. The session, automatic save and the unsaved dot follow every keystroke, not only the first of a run

### After v0.1.2

- [x] P29. Drag a tab out into its own window, and onto another window's tabs
- [x] P30. Drop files and folders from Finder anywhere on a window to open them

### Release

- [x] G1. `scripts/release.sh`: universal build, LZMA DMG and the zip for the install script; ad-hoc signed for v0.1 (Developer ID signing and notarization wait for an Apple developer account)
- [ ] G2. `release.yml` on version tags
- [ ] G3. Sparkle updates
- [ ] G4. Homebrew cask in the `homebrew-brud` tap
- [x] G5. README install section (one-line install script) and first release notes

## Later

One release each, in this order unless priorities change:

- [ ] C9. Parse in the background, so typing in a 10,000-line Swift file stays under 16 ms (about 20 ms on the reference Mac)
- [ ] D9. Grid table editing
- [ ] Regular-expression search (C5 scope note; waiting for the owner's decision)
