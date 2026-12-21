import AppKit
@testable import Brud_Text
import Testing

/// Saving, opening and reverting can lose a user's text, so each path is tested
/// against real files (AGENTS.md, "Destructive changes").
@MainActor
@Suite(.serialized)
struct TextDocumentTests {
    private let plainText = "public.plain-text"
    private let tricky = Data("\u{FEFF}# Title\r\nquotes \"stay\" -- plain\r\nno final newline".utf8)

    private func temporaryFile(_ contents: Data) throws -> URL {
        let url = FileManager.default.temporaryDirectory
            .appending(path: "brud-text-tests-\(UUID().uuidString).md")
        try contents.write(to: url)
        return url
    }

    private func openWithWindow(_ url: URL) throws -> TextDocument {
        let document = try TextDocument(contentsOf: url, ofType: plainText)
        document.makeWindowControllers()
        return document
    }

    private func textView(of document: TextDocument) throws -> NSTextView {
        let root = try #require(document.windowControllers.first?.window?.contentView)
        return try #require(firstTextView(in: root))
    }

    private func firstTextView(in view: NSView) -> NSTextView? {
        if let textView = view as? NSTextView { return textView }
        for subview in view.subviews {
            if let found = firstTextView(in: subview) { return found }
        }
        return nil
    }

    /// AppKit closes the undo group at the end of each event; tests have no
    /// event loop, so they close it themselves.
    private func endEvent(of document: TextDocument) {
        while let undoManager = document.undoManager, undoManager.groupingLevel > 0 {
            undoManager.endUndoGrouping()
        }
    }

    @Test func textViewUsesTheDocumentUndoManager() throws {
        let url = try temporaryFile(tricky)
        defer { try? FileManager.default.removeItem(at: url) }
        let document = try openWithWindow(url)

        #expect(try textView(of: document).undoManager === document.undoManager)
    }

    @Test func openThenSaveKeepsEveryByte() throws {
        let url = try temporaryFile(tricky)
        defer { try? FileManager.default.removeItem(at: url) }
        let document = try openWithWindow(url)

        try document.write(to: url, ofType: plainText)

        #expect(try Data(contentsOf: url) == tricky)
    }

    @Test func typingMarksTheDocumentEditedAndIsSaved() throws {
        let url = try temporaryFile(tricky)
        defer { try? FileManager.default.removeItem(at: url) }
        let document = try openWithWindow(url)
        let view = try textView(of: document)
        #expect(!document.isDocumentEdited)

        view.setSelectedRange(NSRange(location: (view.string as NSString).length, length: 0))
        view.insertText("!", replacementRange: view.selectedRange())
        endEvent(of: document)

        #expect(document.isDocumentEdited)
        try document.write(to: url, ofType: plainText)
        #expect(try Data(contentsOf: url) == tricky + Data("!".utf8))
    }

    @Test func undoReturnsToTheSavedState() throws {
        let url = try temporaryFile(tricky)
        defer { try? FileManager.default.removeItem(at: url) }
        let document = try openWithWindow(url)
        let view = try textView(of: document)

        view.insertText("x", replacementRange: NSRange(location: 0, length: 0))
        endEvent(of: document)
        #expect(document.isDocumentEdited)
        document.undoManager?.undo()

        #expect(!document.isDocumentEdited)
        #expect(try document.data(ofType: plainText) == tricky)
    }

    @Test func revertLoadsTheFileFromDisk() throws {
        let url = try temporaryFile(tricky)
        defer { try? FileManager.default.removeItem(at: url) }
        let document = try openWithWindow(url)
        let changedOnDisk = Data("changed on disk\n".utf8)
        try changedOnDisk.write(to: url)

        try document.revert(toContentsOf: url, ofType: plainText)

        #expect(try document.data(ofType: plainText) == changedOnDisk)
        #expect(try textView(of: document).string == "changed on disk\n")
    }

    @Test func westernFileSavesBackInItsEncoding() throws {
        let western = Data([0x63, 0x61, 0x66, 0xE9, 0x0D, 0x0A]) // "café" + CR LF, code page 1252
        let url = try temporaryFile(western)
        defer { try? FileManager.default.removeItem(at: url) }
        let document = try openWithWindow(url)
        #expect(try textView(of: document).string == "café\r\n")

        try document.write(to: url, ofType: plainText)

        #expect(try Data(contentsOf: url) == western)
    }

    @Test func returnInsertsTheFileLineEnding() throws {
        let url = try temporaryFile(Data("one\r\ntwo".utf8))
        defer { try? FileManager.default.removeItem(at: url) }
        let document = try openWithWindow(url)
        let view = try textView(of: document)
        view.setSelectedRange(NSRange(location: (view.string as NSString).length, length: 0))

        view.insertNewline(nil)

        #expect(view.string == "one\r\ntwo\r\n")
    }

    /// ".ts" is registered as video and ".env" has no type, but both are text.
    @Test(arguments: ["api.ts", "settings.env"])
    func filesWithoutATextTypeOpen(name: String) throws {
        let url = FileManager.default.temporaryDirectory.appending(path: "\(UUID().uuidString)-\(name)")
        try Data("const a = 1;\n".utf8).write(to: url)
        defer { try? FileManager.default.removeItem(at: url) }
        let document = try TextDocument(contentsOf: url, ofType: "public.data")
        document.makeWindowControllers()
        #expect(try textView(of: document).string == "const a = 1;\n")
    }

    @Test func binaryFileFailsWithAClearMessage() throws {
        let url = try temporaryFile(Data([0x89, 0x50, 0x4E, 0x47, 0x00, 0x01]))
        defer { try? FileManager.default.removeItem(at: url) }

        let error = #expect(throws: DocumentError.self) {
            _ = try TextDocument(contentsOf: url, ofType: plainText)
        }

        #expect(error?.errorDescription?.contains(url.lastPathComponent) == true)
    }
}

/// Closing must ask only when something would be lost.
@MainActor
@Suite(.serialized)
struct NothingToSaveTests {
    private func type(_ text: String, into document: TextDocument) throws {
        let root = try #require(document.windowControllers.first?.window?.contentView)
        let textView = try #require(firstTextView(in: root))
        textView.insertText(text, replacementRange: textView.selectedRange())
        document.updateChangeCount(.changeDone)
    }

    private func firstTextView(in view: NSView) -> NSTextView? {
        if let textView = view as? NSTextView { return textView }
        return view.subviews.lazy.compactMap { firstTextView(in: $0) }.first
    }

    @Test func anEmptiedNewNoteHasNothingToSave() throws {
        let document = TextDocument()
        document.makeWindowControllers()
        defer { document.close() }
        try type("draft", into: document)
        #expect(document.isDocumentEdited)
        document.editor?.text = ""
        document.updateChangeCount(.changeDone) // as the deleting keystroke would
        RunLoop.main.run(until: Date().addingTimeInterval(0.2)) // AppKit may update the window later
        #expect(!document.isDocumentEdited)
        #expect(document.windowControllers.first?.window?.isDocumentEdited == false) // no dot on the close button
    }

    @Test func aFileBackToItsSavedTextHasNothingToSave() throws {
        let url = FileManager.default.temporaryDirectory.appending(path: "brud-same-\(UUID().uuidString).md")
        try Data("saved\n".utf8).write(to: url)
        defer { try? FileManager.default.removeItem(at: url) }
        let document = try TextDocument(contentsOf: url, ofType: DocumentType.plainText)
        document.makeWindowControllers()
        defer {
            document.updateChangeCount(.changeCleared)
            document.close()
        }
        try type("x", into: document)
        #expect(document.isDocumentEdited)
        document.editor?.text = "saved\n"
        #expect(!document.isDocumentEdited)
        document.editor?.text = "changed\n"
        #expect(document.isDocumentEdited)
        document.saveAutomaticallyNow()
        document.editor?.text = "saved\n" // the old text, no longer what's on disk
        document.updateChangeCount(.changeDone) // as typing would
        #expect(document.isDocumentEdited)
    }
}
