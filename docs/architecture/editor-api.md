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
    var selectedRange: NSRange { get set }
    var onTextChange: (() -> Void)? { get set }

    func apply(_ theme: Theme)
    func focus()
}
```

| Member | Contract |
| --- | --- |
| `view` | The view to place in a window. |
| `text` | The full raw text. Setting it replaces the text without an undo step (used when loading). |
| `selectedRange` | The selection as a UTF-16 range into `text`. Setting it scrolls the range into view. |
| `onTextChange` | Called after every edit the user makes. |
| `apply(_:)` | Applies a `ThemeKit.Theme` (font and colours). |
| `focus()` | Makes the editor its window's first responder. |

Undo uses the window's undo manager, which for a document window is the
document's, so the edited state and Undo menu work without extra wiring.

### Implementation

`TextViewEngine(theme:)` is the one implementation: `NSTextView` on TextKit 1
(the default in decision 0003 until spike C1 is recorded), plain text only,
with every automatic text substitution turned off and the system find bar on.

### Planned

| Capability | Task |
| --- | --- |
| Language for highlighting | C3 |
| Line numbers, current line, wrap, indentation | C4 |
| Find and replace commands beyond the system find bar | C5 |
| Mode: `source` and `rich` (Markdown only) | D8 |
| Save and restore cursor and scroll state | E3 |

## Rules

- No text-system type appears in a public signature.
- All calls are on the main actor unless a signature says otherwise.
- Switching mode never modifies the text.
- Large-file behaviour (lazy layout, background parsing) is internal; callers
  see the same API for a 1 KB file and a 10 MB file.
