import AppKit
@testable import Brud_Text
import EditorKit
import Testing
import WorkspaceKit

/// Changing encodings and line endings rewrites the user's file, so each is
/// tested on real files (CLAUDE.md, "Destructive changes").
@MainActor
@Suite(.serialized)
struct DocumentFormatTests {
    private func open(_ bytes: [UInt8]) throws -> (TextDocument, URL) {
        let url = FileManager.default.temporaryDirectory.appending(path: "brud-format-\(UUID().uuidString).txt")
        try Data(bytes).write(to: url)
        let document = try TextDocument(contentsOf: url, ofType: DocumentType.plainText)
        document.makeWindowControllers()
        return (document, url)
    }

    private func menuItem(tag: Int) -> NSMenuItem {
        let item = NSMenuItem()
        item.tag = tag
        return item
    }

    private func close(_ document: TextDocument, _ url: URL) {
        document.updateChangeCount(.changeCleared)
        document.close()
        try? FileManager.default.removeItem(at: url)
    }

    @Test func convertingLineEndingsSavesThem() throws {
        let (document, url) = try open(Array("a\nb\n".utf8))
        defer { close(document, url) }
        try document.convertLineEndings(menuItem(tag: #require(TextDocument.lineEndings.firstIndex(of: .crlf))))
        #expect(document.isDocumentEdited)
        document.saveAutomaticallyNow()
        #expect(try Data(contentsOf: url) == Data("a\r\nb\r\n".utf8))
    }

    @Test func savingWithAnotherEncodingWritesItsBytes() throws {
        let (document, url) = try open(Array("café".utf8))
        defer { close(document, url) }
        try document.saveWithEncoding(menuItem(tag: #require(TextDocument.encodings.firstIndex(of: .isoLatin1))))
        document.saveAutomaticallyNow()
        #expect(try Data(contentsOf: url) == Data([0x63, 0x61, 0x66, 0xE9]))
    }

    @Test func reopeningWithAnEncodingRereadsTheFile() throws {
        let (document, url) = try open([0x63, 0x61, 0x66, 0xE9]) // detected as Windows Latin 1
        defer { close(document, url) }
        try document.reopenWithEncoding(menuItem(tag: #require(TextDocument.encodings.firstIndex(of: .isoLatin1))))
        #expect(document.currentText == "café")
        #expect(document.loaded.encoding == .isoLatin1)
        #expect(!document.isDocumentEdited)
    }

    @Test func aChosenLanguageOverridesTheFileName() throws {
        let (document, url) = try open(Array("x = 1\n".utf8))
        defer { close(document, url) }
        #expect(document.editor?.language == .plainText)
        try document.chooseLanguage(menuItem(tag: #require(TextDocument.languages.firstIndex(of: .python))))
        #expect(document.editor?.language == .python)
        document.chooseLanguage(menuItem(tag: -1))
        #expect(document.editor?.language == .plainText)
    }

    @Test func printingLaysOutTheExportedPages() throws {
        let (document, url) = try open(Array("# Title\n\nText.\n".utf8))
        defer { close(document, url) }
        let operation = try document.printOperation(withSettings: [:])
        #expect(operation.view != nil)
        #expect(operation.jobTitle == url.lastPathComponent)
    }
}
