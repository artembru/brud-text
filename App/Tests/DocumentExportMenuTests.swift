import AppKit
@testable import Brud_Text
import EditorKit
import Testing

/// File ▸ Export As writes a rendered copy and leaves the file itself alone.
@MainActor
struct DocumentExportMenuTests {
    @Test func exportWritesAWordFileAndLeavesTheSourceUntouched() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "brud-export-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let source = folder.appending(path: "note.md")
        let markdown = Data("# Title\n\nSome **bold** text.\n".utf8)
        try markdown.write(to: source)

        let document = try TextDocument(contentsOf: source, ofType: "public.plain-text")
        document.makeWindowControllers()
        defer { document.close() }
        let target = folder.appending(path: "note.docx")
        try document.export(as: .docx, to: target)

        let readBack = try NSAttributedString(url: target, options: [:], documentAttributes: nil).string
        #expect(readBack.contains("Some bold text."))
        #expect(!readBack.contains("**"))
        #expect(try Data(contentsOf: source) == markdown)
        #expect(!document.isDocumentEdited)
    }

    @Test func fileMenuListsEveryExportFormat() throws {
        let menu = MainMenu.make()
        let file = try #require(menu.items.first { $0.submenu?.title == String(localized: "File") }?.submenu)
        let export = try #require(file.items.first { $0.title == String(localized: "Export As") }?.submenu)
        #expect(export.items.map(\.title) == ExportFormat.allCases.map(\.title))
    }
}
