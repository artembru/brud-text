import AppKit
import EditorKit
import WorkspaceKit

/// View ▸ Language, and File ▸ Line Endings, Save with Encoding and Reopen
/// with Encoding. A menu item's tag is the index of its choice.
extension TextDocument {
    static let languages = EditorLanguage.allCases
    static let encodings = TextEncoding.allCases
    static let lineEndings = LineEnding.allCases

    /// Tag -1 is "Automatic": the language the file name gives.
    @objc func chooseLanguage(_ sender: NSMenuItem) {
        chosenLanguage = Self.languages.indices.contains(sender.tag) ? Self.languages[sender.tag] : nil
    }

    /// Rewrites every line break; marks the document changed.
    @objc func convertLineEndings(_ sender: NSMenuItem) {
        guard Self.lineEndings.indices.contains(sender.tag), let editor else { return }
        let ending = Self.lineEndings[sender.tag]
        guard ending != loaded.lineEnding else { return }
        let selection = editor.selectedRange
        editor.text = ending.convert(editor.text)
        editor.lineEnding = ending.characters
        loaded.lineEnding = ending
        let length = (editor.text as NSString).length
        editor.selectedRange = NSRange(location: min(selection.location, length), length: 0)
        updateChangeCount(.changeDone)
        textReplaced()
    }

    /// The next save writes this encoding; refused if the text can't be written in it.
    @objc func saveWithEncoding(_ sender: NSMenuItem) {
        guard Self.encodings.indices.contains(sender.tag), let editor else { return }
        let encoding = Self.encodings[sender.tag]
        do {
            _ = try TextFileCodec.encode(editor.text, as: encoding)
        } catch {
            presentError(DocumentError.notRepresentable(encodingName: encoding.displayName))
            return
        }
        loaded.encoding = encoding
        updateChangeCount(.changeDone)
        updateLanguage()
    }

    /// Reads the file again as the chosen encoding, after a warning if that
    /// would drop unsaved changes.
    @objc func reopenWithEncoding(_ sender: NSMenuItem) {
        guard Self.encodings.indices.contains(sender.tag), fileURL != nil else { return }
        let encoding = Self.encodings[sender.tag]
        guard isDocumentEdited, let window = windowForSheet else { return reopen(as: encoding) }
        let alert = NSAlert()
        alert.messageText = String(localized: "Reopen “\(displayName ?? "")” as \(encoding.displayName)?")
        alert.informativeText = String(localized: "Your unsaved changes to this document will be lost.")
        alert.addButton(withTitle: String(localized: "Reopen"))
        alert.addButton(withTitle: String(localized: "Cancel"))
        alert.beginSheetModal(for: window) { [weak self] response in
            if response == .alertFirstButtonReturn { self?.reopen(as: encoding) }
        }
    }

    private func reopen(as encoding: TextEncoding) {
        guard let fileURL, let editor else { return }
        do {
            let decoded = try TextFileCodec.decode(Data(contentsOf: fileURL), as: encoding)
            loaded = decoded
            recordOnDisk(decoded.text)
            editor.text = decoded.text
            editor.lineEnding = decoded.lineEnding.characters
            updateChangeCount(.changeCleared)
            textReplaced()
        } catch {
            presentError(DocumentError.notReadableAs(encodingName: encoding.displayName))
        }
    }

    override func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        switch menuItem.action {
        case #selector(chooseLanguage(_:)):
            let chosen = Self.languages.indices.contains(menuItem.tag) ? Self.languages[menuItem.tag] : nil
            menuItem.state = chosen == chosenLanguage ? .on : .off
            return true
        case #selector(convertLineEndings(_:)):
            menuItem.state = Self.lineEndings[safe: menuItem.tag] == loaded.lineEnding ? .on : .off
            return true
        case #selector(saveWithEncoding(_:)):
            menuItem.state = Self.encodings[safe: menuItem.tag] == loaded.encoding ? .on : .off
            return true
        case #selector(reopenWithEncoding(_:)):
            return fileURL != nil
        default:
            return super.validateMenuItem(menuItem)
        }
    }
}

private extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}
