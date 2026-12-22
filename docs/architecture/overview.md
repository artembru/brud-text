# Architecture overview

Brud Text is a fully native macOS app: Swift 6 on AppKit, one `NSTextView` per
document, and one incremental syntax tree that drives both drawing modes.

## Layers

```
App shell (App/)                 windows, tabs, menus, settings
        |
WorkspaceKit                     documents, file tree, quick open, session
        |
EditorKit                        text view, EditorEngine, highlighting, find
        |
MarkdownKit                      Markdown syntax mapping, rich-mode layout
        |
ThemeKit (used by all)           colours, fonts, themes
```

Dependencies point downward only. `ThemeKit` depends on nothing in the project.

## One text, two modes

The text storage always holds the raw file content.

- **Source mode** draws it in a monospace font with syntax colours for code (decision 0012).
- **Rich mode** draws the same characters differently:
  1. The syntax tree marks each range as marker, heading, list item, quote,
     code, link or image.
  2. Marker characters are hidden, except on the line being edited.
  3. Block ranges get paragraph styles: heading sizes, list indents, quote
     bars, code backgrounds.
  4. Checkboxes and images are drawn as clickable attachments over their
     Markdown text.

Typing, undo and saving act on the raw text in both modes, so switching modes
can never change the file.

Rich mode covers headings, emphasis, lists, task lists, quotes, code blocks,
links, images and tables, which are drawn as aligned monospace text. A slash
menu inserts blocks, drag handles move them, and multiple cursors work in both
modes. Planned: editing tables as a grid.

## Session and recovery

`WorkspaceKit.SessionStore` is the one access layer for persisted session
state: `session.json` (versioned with `formatVersion`) lists the open tabs in
order, and `buffers/<id>.txt` holds the unsaved text of each tab that has
some. Writes are atomic. The app saves the session a second after any change
and when quitting (from `DocumentController.reviewUnsavedDocuments`, before
any window closes), and restores it at launch. System window restoration is
off for document windows so tabs never open twice.

Unsaved text is never dropped silently. If the session can't be saved when
quitting, documents stay edited and AppKit's review asks about each. A session
that can't be read is moved to `Session (unreadable, <date>)` beside the
session folder; until that move succeeds, nothing is saved over it. A single
draft that can't be read is moved to `Unreadable drafts` beside the session
folder, and a draft the store can't read is never deleted.

## Tabs

Tabs are the system's window tabs, one document window per tab, so ordering,
the Window menu, closing and session restore use the standard machinery. Only
the look is ours: `TabStripView` sits in the title bar row (an empty compact
toolbar makes that row 40 pt tall) and draws text tabs with an underline, a
small close button and a dot for unsaved changes. The system tab bar is a title
bar accessory; the strip hides it, because the system refuses to hide it once a
window has two tabs. New documents join the front window's tabs explicitly,
since the system only does that while the app is active.

A tab is dragged with the system's drag and drop, under a private pasteboard
type that only our strips accept. `TabDrag` decides where it lands: beside other
tabs, or in a window of its own once it is clearly above or below the strip.
`TabMover` then moves the window as it is, so its document is never closed. The
session keeps one list of tabs, so after a relaunch they are all in one window.

## Files dropped on a window

Windows accept files anywhere and open them as their own tabs
(`EditorWindowController+FileDrop`); `WorkspaceKit.DroppedItems` sorts files from
folders. The text view would insert the paths, so it hands drags of files to
`EditorEngine.fileDropDestination` and keeps drags of text.

## Sidebar

One `Workspace` (WorkspaceKit) holds the open folder's lazily loaded tree,
the expanded folders, the selected file and the sidebar width. Every
document window's sidebar mirrors it, so native tabs never show different
sidebars. A single FSEvents stream (`FolderWatcher`) refreshes only folders
that changed and were already loaded.

## Finder preview

`QuickLook/` is a sandboxed Quick Look preview extension embedded in the app.
It shows the file in a read-only `EditorKit.TextViewEngine`: Markdown in rich
mode (code blocks highlighted by language), code files with highlighting and
line numbers. HTML is left to the system's own page preview. Files over
200,000 characters are cut with a note.

The packages and grammars are linked once, into `Core/`'s
`BrudCore.framework`, which the app embeds; the preview loads it from the
app's `Frameworks` folder through its runpath, so it carries no copy of its
own.

Development (Debug) builds leave the preview out, because two copies would
compete for the same files.

## Development builds

A Debug build is a separate app, Brud Text Dev, with its own bundle identifier
(`BRUD_APP_NAME` and `BRUD_BUNDLE_ID` in `project.yml`). So it has its own
settings, session folder and running copy, and it claims no file types. It is
built in `build/dev.noindex`, which Spotlight skips, so only the installed app
shows up in searches.
`AppIdentity` leaves out the update check and Make Default
for Text and Code Files.

## Engine boundary

`EditorKit` exposes an `EditorEngine` protocol (see `editor-api.md`). Its one
implementation uses the system `NSTextView` on TextKit 1 (decision 0004). No type
from the text system leaves `EditorKit` and `MarkdownKit`, so the engine can
change later without touching the rest of the app.

## Performance budgets

`scripts/benchmark.sh` measures the editor-side budgets and fails when one is
exceeded. CI runs it on every push and reports the numbers without failing (shared
runners are 5 to 10 times slower); the budgets are enforced on the reference Mac,
an Apple M2, before each release.

Size, launch time, memory and idle CPU were measured by hand on 2026-12-21
(`docs/perf-audit.md`): about 0.34 s to an empty window on a warm launch, 29 MB
with one empty document, and 0% CPU when idle. A launch right after a restart has
not been measured. The 0.1.2 disk image is 2.8 MB.

| Measure | Budget |
| --- | --- |
| Download size (DMG) | Under 15 MB |
| Cold launch to an editable window | Under 0.35 s (a bare AppKit window takes 0.26 s on the reference Mac) |
| Memory with one empty document | Under 80 MB |
| Opening a 10 MB text file | Under 1 s to first editable screen |
| Typing and scrolling | No dropped frames in a 10,000-line Markdown, LaTeX, JavaScript or Python file |
| Idle CPU | 0% with no document changes |
| Third-party dependencies | Parser and highlighting; nothing else without a decision record |

## Distribution

- After an install from the DMG, the app offers once to move it to the Trash
  (`InstallerCleanup`, decision 0010).
- Universal build for Apple silicon and Intel, for macOS 15 or later.
- Published on GitHub Releases as a DMG, and as a zip for the install script.
- Signed ad hoc and not notarized, so macOS asks before the first open of a copy
  downloaded in a browser (decision 0009 covers what else that means).
- The app checks GitHub for a newer release and can run the install script.

Planned, and waiting for an Apple developer account: Developer ID signing and
notarization, a Homebrew cask, and in-app updates through Sparkle.
