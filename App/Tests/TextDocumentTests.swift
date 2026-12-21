import AppKit
@testable import Brud_Text
import Testing

/// Saving, opening and reverting can lose a user's text, so each path is tested
/// against real files (CLAUDE.md, "Destructive changes").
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
        let scrollView = try #require(document.windowControllers.first?.window?.contentView as? NSScrollView)
        return try #require(scrollView.documentView as? NSTextView)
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

    @Test func nonUTF8FileFailsWithAClearMessage() throws {
        let url = try temporaryFile(Data([0x66, 0xFF, 0xFE, 0x6F]))
        defer { try? FileManager.default.removeItem(at: url) }

        let error = #expect(throws: DocumentError.self) {
            _ = try TextDocument(contentsOf: url, ofType: plainText)
        }

        #expect(error?.errorDescription?.contains(url.lastPathComponent) == true)
    }
}
