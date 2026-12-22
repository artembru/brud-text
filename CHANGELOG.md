# Changelog

All notable changes are recorded here, in the format of
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/). Versions follow
[Semantic Versioning](https://semver.org/).

## [Unreleased]

### Added

- Drag a tab out of the tab bar to give it a window of its own, or onto another
  window's tab bar to move it there. Unsaved text, undo and the place in the text
  come along, and Escape cancels.
- Drop files from Finder anywhere on a window to open them as its tabs, and a
  folder to open it in the sidebar. Files dropped on the text used to insert
  their path.

### Changed

- Tabs of a window in the background can be selected and dragged with one press.

## [0.1.2] - 2026-12-22

### Added

- LaTeX: colours for commands, math, comments and verbatim text in `.tex`,
  `.ltx`, `.sty` and `.cls` files and in Markdown code blocks, and Toggle
  Comment with `%`. The Finder preview shows these files too.
- After an install from the disk image, Brud Text offers once to move it to the
  Trash.
- Brud Text ▸ Make Default for Text and Code Files… replaces the Markdown-only
  command. You pick groups of formats, and macOS asks you to confirm each type.
- Colours for code in every highlighted language, in code blocks inside Markdown
  and in the Finder preview. The Syntax Colors switch in the title bar of a code
  file, also in the View menu (⌃⌘C) and in Settings, switches back to greys.

### Changed

- Typing is faster in long code files.
- The Finder preview reads only the start of a very large file, so it opens at
  once, and also covers `.command` and `.geojson` files.
- Builds made from source are a separate app, Brud Text Dev, with their own tabs
  and settings, so they no longer show up as a second Brud Text.
- The disk image opens with a clear drag-to-Applications window, which also says
  to open the app once: that is what turns on the Finder preview.

### Fixed

- The downloaded app opens. macOS refused to start 0.1.0 and 0.1.1, because
  their signature didn't allow the app to load its own framework. Those versions
  can't offer the update themselves, so run the install line again.
- Finder suggests Brud Text for LaTeX files under Open With. Another app that
  already opens them stays the default.
- Text typed after the first character of a run is kept if the app crashes, and
  Save Automatically saves it. Before, both could stop at that first character.
- The unsaved dot goes away when typing is deleted again, and comes back when the
  text differs from the file.
- A line cut off by the top edge of the window has its colours after a jump.
- Long lines no longer run under the minimap after a setting changes.
- Lines indented with tabs have their colours in the minimap.
- A save that fails (a read-only folder, a full disk) leaves the document
  marked as unsaved, so closing still asks and the text is still kept for the
  next launch. Saving a copy no longer marks the original as saved.
- Quitting when the open tabs can't be kept for the next launch now says so and
  asks about each unsaved document, instead of quitting and losing the text.
- A saved session that can't be read (damaged, or from a newer version) is moved
  to a dated folder beside the session folder instead of being overwritten, and
  Brud Text says where it is.
- Unsaved text that can't be read at launch is kept in an "Unreadable drafts"
  folder, and Brud Text says so. Its tab used to reopen without it, and the next
  save deleted it.

## [0.1.1] - 2026-12-21

### Added

- Update check: when Brud Text opens it asks GitHub whether a newer release
  is out and offers Update Now, which installs it and reopens the app with
  your tabs. Brud Text ▸ Check for Updates… does the same on demand; Settings
  ▸ General turns the check off. This is the app's only network request.

### Fixed

- An emptied new note, or a file back to its saved text, no longer shows the
  unsaved dot on the window's close button.
- Highlighting grammars are found on every toolchain (older Xcode keeps
  resource files in a different place inside their bundles).

## [0.1.0] - 2026-12-21

### Added

- Project plan, architecture overview, decision records and workstream briefs.
- XcodeGen project, the four package skeletons, SwiftLint and SwiftFormat
  configuration, developer scripts and the CI workflow.
- `EditorEngine` protocol v1 with an `NSTextView` (TextKit 1) implementation.
- A document window that opens, edits and saves UTF-8 text files without
  changing bytes the user did not edit, with native tabs and the find bar.
- Test fixtures for every Markdown block type and for byte-exact edge cases,
  plus `scripts/make-fixtures.sh` for the 10,000-line and 10 MB benchmark files.
- Native tabs: New Tab (⌘T) and the tab bar's "+" button, tab navigation,
  Move Tab to New Window and Merge All Windows; documents always open as tabs.
- Full main menu: Open Recent, Show Tab Bar, Show All Tabs, Delete and a Help
  menu with the system search field.
- Line numbers in a gutter, a current-line highlight, Wrap Lines and Show
  Line Numbers in the View menu, auto-indent on Return, and Shift Right (⌘])
  and Shift Left (⌘[).
- Light and dark themes from the brand colour tokens, switching with the
  system appearance.
- `scripts/benchmark.sh` and a CI job that check opening, jumping, scrolling
  and typing in the large fixtures against the performance budgets.
- Markdown highlighting with tree-sitter: markers, URLs and list numbers
  recede and code is set in a softer ink, in light and dark. New notes and
  Markdown files are highlighted; other files stay plain.
- Encodings: UTF-8 with or without a byte-order mark, UTF-16 with a mark,
  and Western (Windows Latin 1, then ISO Latin 1) files open and save back in
  their own encoding. Return inserts the file's own line break. Binary files
  are refused with a clear message.
- Session restore and recovery: open tabs, their order, cursor position and
  unsaved text are kept in `~/Library/Application Support/Brud Text/Session`,
  saved a second after each change and on quit. Quitting no longer asks to
  save; everything comes back at the next launch, also after a crash.
  Closing a single window still asks.
- Brud Text registers as an app for Markdown files (default rank) and for
  other text (alternative rank). Brud Text ▸ Make Default for Markdown Files
  asks macOS to open `.md` files with it.
- Folder sidebar: File ▸ Open Folder… (⇧⌘O) shows a folder beside every
  tab, identical in all windows (expanded folders, selection and width are
  shared). Selecting a file opens it as a tab; the active tab's file is
  highlighted; files added, removed or renamed outside the app appear within
  a second; View ▸ Show Sidebar (⌃⌘S). An open tab without unsaved edits
  reloads when another app changes its file. The folder is part of the
  session.
- Quick open: File ▸ Quick Open… (⌘P) finds any file in the open folder by
  typing parts of its path; arrows pick, Return opens it as a tab. The index
  is built in the background (hidden files skipped, capped at 50,000 files)
  and follows changes on disk.
- Rich mode (View ▸ Rich Mode, ⇧⌘M) for Markdown: headings at their sizes,
  bold, italic, strikethrough, inline code and code blocks, links with the
  URL hidden, quotes indented, in the proportional system font. Markers are
  hidden except on the line being edited, so what you type always shows.
  The file never changes: switching back gives byte-identical text, with
  the cursor and first visible line kept.
- Rich mode lists and quotes: bullets drawn as •, numbers dimmed, wrapped
  lines indented under the text, task markers drawn as checkboxes that
  toggle `[ ]` and `[x]` on click (undoable), done tasks struck through, and
  a bar beside quotes.
- Rich mode images: `![alt](path)` shows the image below its line, scaled to
  fit, for local files and paths relative to the document. Remote images are
  never fetched. Tables are set in the monospaced font so columns align.
- Finder preview: pressing Space on a Markdown file in Finder shows it the
  way rich mode draws it (a Quick Look extension, sandboxed, no web view).
  Long files show their first 200,000 characters with a note. Task lists
  show the same drawn checkboxes as the editor (`RichTextView`, shared).
- Highlighting for JSON, HTML, TOML, CSS, YAML, JavaScript, TypeScript and
  TSX, Python, Shell, Swift and SQL, chosen by file name (decision 0007),
  and inside Markdown code fences that name one of them, in both modes.
- Slash menu in Markdown: typing `/` at the start of a line or after a space
  lists blocks to insert (headings, lists, task, quote, code block, table,
  divider, link, image, today's date); typing filters, arrows pick, Return
  or Tab inserts plain Markdown as one undoable edit, Escape closes.
- Edit ▸ Move Block Up / Move Block Down (⌃⌘↑ / ⌃⌘↓) in Markdown: swaps the
  block at the cursor (paragraph, heading, code block, quote, table, a whole
  list, or a list item among its siblings) with its neighbour, keeping the
  spacing, as one undoable edit.
- Rich mode drag handles: a grip appears left of the block under the
  pointer; drag it to move the block among its siblings (an insertion line
  shows where, Escape cancels), click it to select the block. One undo
  reverts the whole move.
- Multiple cursors (Edit ▸ Multiple Cursors): Option-click adds a cursor,
  ⌃⇧↑/↓ adds one above or below, ⌘D adds the next occurrence of the
  selection, ⌃⌘G selects every occurrence, ⇧⌘L puts a cursor at the end of
  each selected line. Typing, Delete, Return, Tab and the arrow keys act at
  every cursor as one undo step; Escape returns to one cursor.
- Settings window (Brud Text ▸ Settings…, ⌘,): source and rich-mode font
  sizes, line numbers, wrapping, tabs or spaces, opening Markdown in rich
  mode, light or dark appearance, and buttons to make Brud Text the default
  for Markdown and to open the Finder preview settings. Changes apply at
  once to every open document.
- Markdown tables in rich mode and the Finder preview: aligned columns
  (left, centre or right as the delimiter row says), a bold header with a
  rule, and emphasis or code inside cells drawn as such. While the cursor
  is in a table it shows as plain Markdown for editing.
- Any file can be opened as text: TypeScript (`.ts` is registered as video
  on macOS), `.env`, `.conf`, Go, Rust and other files without a text type
  were greyed out in the Open panel. Brud Text is never suggested as their
  default; binary files are still refused with a clear message.
- The Finder preview highlights code: code blocks in Markdown by their
  language, and Swift, Python, Shell, JavaScript, TypeScript, CSS, JSON,
  YAML and TOML files with line numbers. The preview is the editor itself,
  read-only.
- A rich/source toggle at the right end of the title bar for Markdown
  documents: one click switches the view; it follows ⇧⌘M and the menu.
- Minimap beside the text, on by default: a miniature of the text with its
  highlight colours and the visible part marked; click or drag to scroll.
  It hides itself when the document fits the window and in rich mode, and
  View ▸ Show Minimap (⌥⌘M) or Settings turns it off.
- The Finder preview is a light, look-only view: no minimap, no caret,
  selection, current-line band, drag handles or checkbox clicks; Markdown
  shows rich from the first line and opens at the top of the document.
- Typing settings and Edit menu commands: smart quotes, smart dashes and
  text replacement (all off by default), close brackets and quotes, and spell
  and grammar checking (spelling on in Markdown and plain text, never in code).
- View ▸ Zoom In, Zoom Out and Actual Size (⌘+, ⌘−, ⌘0).
- A status bar under the editor: word and character counts (of the selection
  too), line and column, language, encoding and line endings; it can be hidden.
- Format menu: Bold, Italic, Inline Code, Link, Toggle Checkbox and Heading
  1 to 6; Edit ▸ Lines: Toggle Comment, Duplicate Line, Move Line Up and Down,
  Go to Line.
- Brud Text ▸ Acknowledgements lists the open-source licenses.
- Sidebar file actions in a context menu and in File ▸ Folder: New File, New
  Folder, Rename, Move to Trash, Reveal in Finder, Copy Path.
- View ▸ Language, and File ▸ Line Endings, Save with Encoding and Reopen with
  Encoding, per document.
- File ▸ Print (⇧⌘P) prints the same pages as the PDF export.
- View ▸ Show Invisible Characters (⇧⌘I) and File ▸ Save Automatically.
- Help menu: Keyboard Shortcuts (generated from the menus), the GitHub page,
  Report an Issue and Acknowledgements.
- Only one copy runs at a time: a second copy hands its files to the running
  one and quits, so two copies can't overwrite each other's saved tabs.
- The sidebar says when a folder is empty.
- Settings: source and rich mode font families, rich mode line height and
  page width, in a window with General, Editor, Fonts and Typing tabs.
- File ▸ Export As: PDF, Word (.docx), Word 97 (.doc), Rich Text (.rtf) and
  Web Page (.html). Markdown exports as rich mode shows it, without markers,
  with checkboxes, bullets and real tables; code exports with its
  highlighting. The file itself is never changed.
- Versioning: `VERSION` is the single source, the build number is the commit
  count, and `scripts/version.sh` bumps, records and tags a version.

### Fixed

- The slash menu comes back when Backspace makes the typed name match again
  (it used to close for good after one wrong letter).

- Closing asks to save only when something would be lost: a new note
  emptied again, or a file edited back to exactly what's on disk, closes
  without a prompt.

- Opening a file from Finder while the app was closed, when that file was
  also in the saved session, gave two tabs; the launch now reuses the
  session's tab and its unsaved text.
- Rich mode checkboxes have a 24-point click area.

- Typing now marks a document as edited, so closing it asks to save instead
  of dropping unsaved text. The window hands the text view the document's
  undo manager; app tests cover save, edit, undo, revert and unreadable files.

### Changed

- Rich mode is now called Live Preview (View ▸ Live Preview, ⇧⌘M), and the
  two title-bar icons are one "Live Preview" on/off switch. The code and the
  architecture docs keep the internal name "rich mode".

- The editor uses TextKit 1 with non-contiguous layout (decision 0004), which
  keeps typing and jumping instant in a 10 MB file.
