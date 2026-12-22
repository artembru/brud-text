# Editor API

The contract between the editor packages (`EditorKit`, `MarkdownKit`) and the
rest of the app. Workstream C owns this file. Any change to a public API in
those packages updates this file in the same pull request.

Status: **v1**. Capabilities still marked *planned* arrive with the roadmap
task named next to them and are added here when they land.

## EditorEngine

One instance per open document. It owns the text view and hides the text
system. Declared in `Packages/EditorKit/Sources/EditorKit/EditorEngine.swift`.

```swift
@MainActor
public protocol EditorEngine: AnyObject {
    var view: NSView { get }
    var text: String { get set }
    var textLength: Int { get }
    var selectedRange: NSRange { get set }
    var onTextChange: (() -> Void)? { get set }
    var onSelectionChange: (() -> Void)? { get set }
    var typingOptions: TypingOptions { get set }
    var language: EditorLanguage { get set }
    var isHighlighting: Bool { get }
    var documentFolder: URL? { get set }
    var showsLineNumbers: Bool { get set }
    var wrapsLines: Bool { get set }
    var showsMinimap: Bool { get set }
    var isEditable: Bool { get set }
    var indentUnit: String { get set }
    var lineEnding: String { get set }
    var mode: EditorMode { get set }
    var isRichModeAvailable: Bool { get }
    var onModeChange: (() -> Void)? { get set }

    func apply(_ theme: Theme)
    func focus()
    var showsInvisibles: Bool { get set }
    var lineCount: Int { get }
    func goToLine(_ line: Int)
    func lineAndColumn(at offset: Int) -> (line: Int, column: Int)
    var fileDropDestination: NSDraggingDestination? { get set }
    func keepFirstVisibleLine(during change: () -> Void)
    func scrollToTop()
    func exportDocument() throws -> NSAttributedString
}
```

| Member | Contract |
| --- | --- |
| `view` | The view to place in a window. |
| `text` | The full raw text. Setting it replaces the text without an undo step (used when loading). |
| `textLength` | The length of `text` in UTF-16 units. Cheap at any size, unlike reading `text`. |
| `selectedRange` | The selection as a UTF-16 range into `text`. Setting it scrolls the range into view. |
| `onTextChange` | Called after every edit the user makes. |
| `mode` | `EditorMode.source` or `.rich`. Rich is available only for highlighted Markdown; setting it otherwise keeps source. Switching keeps the caret and the first visible line and never changes the text. |
| `onModeChange` | Called after the mode, its availability or `isHighlighting` changes, so controls such as the title-bar switch stay in step. |
| `isRichModeAvailable` | True for Markdown under the highlighting size limit. |
| `documentFolder` | The open file's folder; rich mode resolves relative image paths against it. |
| `showsLineNumbers` | Line numbers in source mode; kept while rich mode hides them. |
| `wrapsLines` | Soft wrap on or off. |
| `showsMinimap` | The overview beside the text; hidden anyway when the document fits the window. |
| `isEditable` | False for read-only views such as the Finder preview. |
| `indentUnit` | What Shift Right inserts: a tab or spaces. |
| `lineEnding` | The break Return inserts (`"\n"`, `"\r\n"` or `"\r"`), set from the file so new lines match it. |
| `language` | An `EditorLanguage`. All but `.plainText` are highlighted: LaTeX by a native scanner (decision 0008), the rest with tree-sitter (decisions 0005 and 0007); files over 5,000,000 UTF-16 units are not. |
| `isHighlighting` | True while the text is highlighted; false for plain text and files over the size limit. |
| `apply(_:)` | Applies a `ThemeKit.Theme` (font and colours). |
| `focus()` | Makes the editor its window's first responder. |
| `fileDropDestination` | Gets drags of files over the text, which would otherwise insert their paths; dragged text stays with the editor. Held weakly. |
| `keepFirstVisibleLine(during:)` | Runs a change of the view's size, such as a move to another window, and keeps the first line on screen in place. |
| `scrollToTop()` | Shows the start of the document. |
| `onSelectionChange` | Called after the caret or selection moves (the status bar). |
| `typingOptions` | Smart quotes, dashes, text replacement, closing brackets and quotes, spelling and grammar. Everything that rewrites text is off by default; spelling is checked in Markdown and plain text only. |
| `showsInvisibles` | Marks for spaces, tabs and line ends, drawn over the visible text in source mode; the text is unchanged. |
| `lineCount`, `goToLine(_:)`, `lineAndColumn(at:)` | Lines are 1-based. Go to Line clamps to the document and focuses the editor. |
| `exportDocument()` | The document as it should look on paper, for File ▸ Export As: Markdown as rich mode shows it, with markers removed and pipe tables as text tables; other text in the source font with its highlighting. Light colours whatever the appearance. Never changes the text. |

`DocumentExport.write(_:as:to:)` writes that document as PDF (laid out on
the system's paper size), Word `.docx` (EditorKit's own writer, because the
system writer drops tables), Word 97 `.doc`, RTF or HTML (the system
writers). Formats other than PDF get Helvetica Neue and Menlo in place of
the system fonts, which other computers don't have.

Undo uses the window's undo manager, which for a document window is the
document's, so the edited state and Undo menu work without extra wiring.

### Implementation

`TextViewEngine(theme:)` is the one implementation: `NSTextView` on TextKit 1
with non-contiguous layout (decision 0004), plain text only,
with every automatic text substitution turned off and the system find bar on.

### Commands

`EditorCommand` holds the selectors the editor answers through the responder
chain, so menus can target them without knowing the text view's type:

| Selector | Effect |
| --- | --- |
| `toggleLineNumbers` | Shows or hides the line-number gutter (checked when visible) |
| `toggleSoftWrap` | Turns soft wrap on or off (checked when on) |
| `shiftRight` | Indents every selected line by one tab |
| `toggleRichMode` | Switches between source and rich mode (checked in rich mode) |
| `shiftLeft` | Removes one tab or up to four spaces from every selected line |

A new line copies the indentation of the line it breaks. Line numbers come
from an incremental line index (`\n`, `\r\n` and `\r` all end a line), so
drawing the gutter never counts lines from the top of the file.

### Planned

| Capability | Task |
| --- | --- |
| Find and replace commands beyond the system find bar | C5 |
| Save and restore cursor and scroll state | E3 |

## Preview

`TextViewEngine.showPreview(of:language:)` sets an engine up for looking only, as
the Finder preview does: Markdown in rich mode, code with its colours and line
numbers. `WorkspaceKit.PreviewText` reads the start of the file for it.

## Parsing

`MarkdownKit` adds `Parser.parse(tree:text:)`, which both packages use in place
of the library's string reader: it is much faster on text from a text view.

## Rules

- No text-system type appears in a public signature.
- All calls are on the main actor unless a signature says otherwise.
- Switching mode never modifies the text.
- Large-file behaviour (lazy layout, background parsing) is internal; callers
  see the same API for a 1 KB file and a 10 MB file.
