import AppKit
import EditorKit
import MarkdownKit
import ThemeKit
import WorkspaceKit

/// One open text file. The Objective-C name matches `NSDocumentClass` in
/// project.yml, which cannot use the module-qualified Swift name.
@objc(BrudTextDocument)
final class TextDocument: NSDocument {
    /// The file as read, kept until the window (and so the engine) exists.
    /// New documents are UTF-8 with LF line breaks.
    private var loaded = DecodedText(text: "", encoding: .utf8, lineEnding: .lf)
    private var engine: EditorEngine?

    override nonisolated static var autosavesInPlace: Bool {
        // Autosave and recovery arrive with E2; until then closing asks to save.
        false
    }

    override func makeWindowControllers() {
        let engine = TextViewEngine(theme: .standard())
        engine.text = loaded.text
        engine.lineEnding = loaded.lineEnding.characters
        self.engine = engine
        updateLanguage()
        addWindowController(EditorWindowController(engine: engine))
    }

    override var fileURL: URL? {
        didSet { updateLanguage() }
    }

    /// Markdown files and new notes are highlighted as Markdown; anything
    /// else saved under another extension is plain text.
    private func updateLanguage() {
        let isMarkdown = fileURL.map { MarkdownFile.isMarkdown(fileExtension: $0.pathExtension) } ?? true
        engine?.language = isMarkdown ? .markdown : .plainText
    }

    override func data(ofType _: String) throws -> Data {
        do {
            return try TextFileCodec.encode(engine?.text ?? loaded.text, as: loaded.encoding)
        } catch {
            throw DocumentError.notRepresentable(encodingName: loaded.encoding.displayName)
        }
    }

    override nonisolated func read(from data: Data, ofType _: String) throws {
        // AppKit reads on the main thread unless canConcurrentlyReadDocuments
        // is overridden, which this class does not do.
        try MainActor.assumeIsolated {
            do {
                loaded = try TextFileCodec.decode(data)
                engine?.text = loaded.text
                engine?.lineEnding = loaded.lineEnding.characters
            } catch {
                throw DocumentError.notText(fileName: fileURL?.lastPathComponent ?? "")
            }
        }
    }

    override func prepareSavePanel(_ savePanel: NSSavePanel) -> Bool {
        // Let people name a file note.md or prompt.txt without a type prompt.
        savePanel.allowsOtherFileTypes = true
        return true
    }
}
