import AppKit
import EditorKit
import ThemeKit
import WorkspaceKit

/// One open text file. The Objective-C name matches `NSDocumentClass` in
/// project.yml, which cannot use the module-qualified Swift name.
@objc(BrudTextDocument)
final class TextDocument: NSDocument {
    /// The file as read, kept until the window (and so the engine) exists.
    /// New documents are UTF-8 with LF line breaks.
    /// The file's text as read, with its encoding and line endings; the
    /// format extension changes the last two.
    var loaded = DecodedText(text: "", encoding: .utf8, lineEnding: .lf)
    /// What the file on disk holds, as last read or written; nil for a
    /// note never saved.
    private var onDisk: DecodedText?
    /// What the save in progress is writing; becomes `onDisk` if it succeeds.
    private var beingWritten: DecodedText?
    private var engine: EditorEngine?
    /// Set while an automatic save is waiting, so typing schedules only one.
    var automaticSaveScheduled = false

    /// View ▸ Language: overrides the language the file name gives.
    var chosenLanguage: EditorLanguage? {
        didSet { updateLanguage() }
    }

    /// The editor, for commands in extensions (Go to Line, Export).
    var editor: EditorEngine? { engine }
    private var statusBar: StatusBarController?
    /// Names this tab in the session; kept across launches.
    private(set) var sessionID = UUID()
    /// Unsaved text from the session, applied once the engine exists.
    private var pendingUnsavedText: String?

    override nonisolated static var autosavesInPlace: Bool {
        // Autosave and recovery arrive with E2; until then closing asks to save.
        false
    }

    override func makeWindowControllers() {
        let settings = SettingsController.shared
        let engine = TextViewEngine(theme: settings.theme)
        engine.text = loaded.text
        engine.lineEnding = loaded.lineEnding.characters
        self.engine = engine
        updateLanguage()
        apply(settings.settings, theme: settings.theme)
        if settings.settings.markdownOpensInRichMode { engine.mode = .rich }
        if let unsaved = pendingUnsavedText {
            engine.text = unsaved
            pendingUnsavedText = nil
            updateChangeCount(.changeDone)
        }
        let statusBar = StatusBarController(engine: engine) { [weak self] in
            (self?.loaded.encoding ?? .utf8, self?.loaded.lineEnding ?? .lf)
        }
        self.statusBar = statusBar
        let windowController = EditorWindowController(engine: engine, statusBar: statusBar.view)
        windowController.pane.showsStatusBar = settings.settings.showsStatusBar
        addWindowController(windowController)
        statusBar.update()
    }

    /// Applies the Settings window's choices to this document's editor.
    func apply(_ settings: AppSettings, theme: Theme) {
        guard let engine else { return }
        engine.apply(theme)
        engine.showsLineNumbers = settings.showsLineNumbers
        engine.wrapsLines = settings.wrapsLines
        engine.showsMinimap = settings.showsMinimap
        engine.showsInvisibles = settings.showsInvisibles
        engine.indentUnit = settings.indentUnit
        engine.typingOptions = TypingOptions(
            smartQuotes: settings.smartQuotes,
            smartDashes: settings.smartDashes,
            textReplacement: settings.textReplacement,
            checksSpelling: settings.checksSpelling,
            checksGrammar: settings.checksGrammar,
            closesBrackets: settings.closesBrackets
        )
        for case let controller as EditorWindowController in windowControllers {
            controller.pane.showsStatusBar = settings.showsStatusBar
        }
    }

    /// Writes the rendered document; the file itself is not touched.
    func export(as format: ExportFormat, to url: URL) throws {
        guard let engine else { throw ExportError.writeFailed(format) }
        try DocumentExport.write(engine.exportDocument(), as: format, to: url)
    }

    var editorModeForTesting: EditorMode? { engine?.mode }

    func setEditorModeForTesting(_ mode: EditorMode) {
        engine?.mode = mode
    }

    var currentText: String {
        engine?.text ?? pendingUnsavedText ?? loaded.text
    }

    var sessionDocument: SessionDocument {
        let selection = engine?.selectedRange ?? NSRange(location: 0, length: 0)
        return SessionDocument(
            id: sessionID,
            filePath: fileURL?.path,
            hasUnsavedText: isDocumentEdited,
            selectionLocation: selection.location,
            selectionLength: selection.length
        )
    }

    /// Takes the identity and unsaved text of a tab from the last session.
    func restore(sessionID: UUID, unsavedText: String?) {
        self.sessionID = sessionID
        pendingUnsavedText = unsavedText
    }

    /// A saved tab for a file that this launch already opened (from Finder,
    /// say): the open document takes the tab's identity and, if the user
    /// hasn't touched it yet, its unsaved text, so there is one tab per file.
    func adoptSessionTab(sessionID: UUID, unsavedText: String?) {
        self.sessionID = sessionID
        guard let unsavedText, !isDocumentEdited else { return }
        guard let engine else {
            pendingUnsavedText = unsavedText
            return
        }
        engine.text = unsavedText
        updateChangeCount(.changeDone)
        textReplaced()
    }

    /// The text was replaced in code (session, reload, conversions), which
    /// the editor doesn't report as typing: recount for the status bar.
    func textReplaced() {
        statusBar?.recount()
    }

    func restoreSelection(location: Int, length: Int) {
        let textLength = (currentText as NSString).length
        let start = min(location, textLength)
        engine?.selectedRange = NSRange(location: start, length: min(length, textLength - start))
    }

    /// Every edit, save, undo and revert passes through here, so the session
    /// follows the document without hooks elsewhere.
    override func updateChangeCount(_ change: NSDocument.ChangeType) {
        super.updateChangeCount(change)
        SessionController.shared.scheduleSave()
        if change == .changeDone || change == .changeUndone || change == .changeRedone { scheduleAutomaticSave() }
        // The close button's dot follows this document's own answer, so an
        // emptied new note or a file back to its saved text shows no dot.
        let edited = isDocumentEdited
        for controller in windowControllers {
            controller.window?.isDocumentEdited = edited
        }
        // The tab strip shows a dot for unsaved changes.
        NotificationCenter.default.post(name: .editorTabsChanged, object: self)
    }

    /// Another app changed the file. A tab without unsaved edits reloads it;
    /// a tab with edits keeps them, and saving later asks which to keep.
    override nonisolated func presentedItemDidChange() {
        super.presentedItemDidChange()
        Task { @MainActor in reloadFromDiskIfUnchanged() }
    }

    private func reloadFromDiskIfUnchanged() {
        guard !isDocumentEdited, let fileURL, let fileType,
              let modified = try? fileURL.resourceValues(forKeys: [.contentModificationDateKey])
                  .contentModificationDate,
              modified != fileModificationDate
        else { return }
        let selection = engine?.selectedRange
        do {
            try revert(toContentsOf: fileURL, ofType: fileType)
            // Keep the caret where it was rather than jumping to the top.
            if let selection { restoreSelection(location: selection.location, length: selection.length) }
            textReplaced()
        } catch {
            presentError(error)
        }
    }

    override func close() {
        super.close()
        SessionController.shared.scheduleSave()
    }

    override var fileURL: URL? {
        // AppKit sets this on the main thread; older SDKs don't mark the setter so.
        didSet { MainActor.assumeIsolated { updateLanguage() } }
    }

    /// The language follows the file name; new notes are Markdown. Images in
    /// rich mode resolve against the file's folder.
    func updateLanguage() {
        engine?.language = chosenLanguage
            ?? fileURL.map { EditorLanguage(fileName: $0.lastPathComponent) } ?? .markdown
        engine?.documentFolder = fileURL?.deletingLastPathComponent()
        statusBar?.update()
    }

    /// Edits that end where they started are no change: an emptied new
    /// note, or a file back to exactly what's on disk, closes without asking.
    override var isDocumentEdited: Bool {
        super.isDocumentEdited && !matchesSavedState
    }

    private var matchesSavedState: Bool {
        guard let onDisk else { return currentText.isEmpty }
        return loaded.encoding == onDisk.encoding && loaded.lineEnding == onDisk.lineEnding && currentText == onDisk
            .text
    }

    /// Records what the file holds now, after reading it.
    func recordOnDisk(_ text: String) {
        onDisk = DecodedText(text: text, encoding: loaded.encoding, lineEnding: loaded.lineEnding)
    }

    override func data(ofType _: String) throws -> Data {
        do {
            let text = engine?.text ?? loaded.text
            let data = try TextFileCodec.encode(text, as: loaded.encoding)
            beingWritten = DecodedText(text: text, encoding: loaded.encoding, lineEnding: loaded.lineEnding)
            return data
        } catch {
            throw DocumentError.notRepresentable(encodingName: loaded.encoding.displayName)
        }
    }

    /// The saved state changes only after the file is written: a failed save
    /// must leave the document edited, or closing would drop the text.
    override nonisolated func writeSafely(
        to url: URL,
        ofType typeName: String,
        for saveOperation: NSDocument.SaveOperationType
    ) throws {
        try super.writeSafely(to: url, ofType: typeName, for: saveOperation)
        // AppKit writes on the main thread unless canAsynchronouslyWrite is
        // overridden, which this class does not do.
        MainActor.assumeIsolated {
            // Save To writes a copy; the document's own file stays as it was.
            if saveOperation != .saveToOperation, let beingWritten { onDisk = beingWritten }
            beingWritten = nil
        }
    }

    override nonisolated func read(from data: Data, ofType _: String) throws {
        // AppKit reads on the main thread unless canConcurrentlyReadDocuments
        // is overridden, which this class does not do.
        try MainActor.assumeIsolated {
            do {
                loaded = try TextFileCodec.decode(data)
                recordOnDisk(loaded.text)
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
