import AppKit

/// Edit ▸ Lines ▸ Go to Line… (⌘L).
extension TextDocument {
    @objc func goToLine(_: Any?) {
        guard let window = windowForSheet, let engine = editor else { return }
        let alert = NSAlert()
        alert.messageText = String(localized: "Go to Line")
        alert.informativeText = String(localized: "Enter a line number from 1 to \(engine.lineCount).")
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 200, height: 24))
        field.placeholderString = String(localized: "Line number")
        alert.accessoryView = field
        alert.addButton(withTitle: String(localized: "Go"))
        alert.addButton(withTitle: String(localized: "Cancel"))
        alert.window.initialFirstResponder = field
        alert.beginSheetModal(for: window) { response in
            guard response == .alertFirstButtonReturn,
                  let line = Int(field.stringValue.trimmingCharacters(in: .whitespaces))
            else { return }
            engine.goToLine(line)
        }
    }
}
