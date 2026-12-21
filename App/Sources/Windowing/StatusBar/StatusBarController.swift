import AppKit
import EditorKit
import WorkspaceKit

/// Keeps the status bar in step with the editor. Counting runs off the main
/// thread, a moment after typing pauses, so a large file never slows typing.
@MainActor
final class StatusBarController {
    let view = StatusBarView()
    private let engine: EditorEngine
    /// The file's encoding and line endings, which only the document knows.
    private let fileFormat: () -> (encoding: TextEncoding, lineEnding: LineEnding)
    private var documentCounts: TextStatistics?
    private var countTask: Task<Void, Never>?
    private var countScheduled = false

    init(engine: EditorEngine, fileFormat: @escaping () -> (encoding: TextEncoding, lineEnding: LineEnding)) {
        self.engine = engine
        self.fileFormat = fileFormat
        engine.onTextChange = { [weak self] in self?.textChanged() }
        engine.onSelectionChange = { [weak self] in self?.update() }
        recount()
    }

    func textChanged() {
        guard !countScheduled else { return }
        countScheduled = true
        DispatchQueue.main.asyncAfter(deadline: .now() + StatusBarLayout.countDelay) { [weak self] in
            self?.countScheduled = false
            self?.recount()
        }
    }

    /// Counts the whole text in the background, then shows it.
    @discardableResult
    func recount() -> Task<Void, Never> {
        countTask?.cancel()
        let text = engine.text
        let task = Task { [weak self] in
            let counts = await Task.detached(priority: .utility) { TextStatistics(counting: text) }.value
            guard !Task.isCancelled else { return }
            self?.documentCounts = counts
            self?.update()
        }
        countTask = task
        return task
    }

    /// Position, language and format; counts of the selection when there is one.
    func update() {
        let selection = engine.selectedRange
        let position = engine.lineAndColumn(at: selection.location)
        let format = fileFormat()
        view.detailsText = [
            String(localized: "Line \(position.line), Column \(position.column)"),
            engine.language.displayName,
            format.encoding.displayName,
            format.lineEnding.displayName,
        ].joined(separator: "   ")
        guard let documentCounts else { return }
        let words = documentCounts.words.formatted()
        let characters = documentCounts.characters.formatted()
        if selection.length > 0, selection.length <= StatusBarController.selectionCountLimit {
            let selected = TextStatistics(counting: (engine.text as NSString).substring(with: selection))
            let selectedWords = selected.words.formatted()
            let selectedCharacters = selected.characters.formatted()
            view.countsText = String(
                localized: "\(selectedWords) of \(words) words, \(selectedCharacters) of \(characters) characters"
            )
        } else {
            view.countsText = String(localized: "\(words) words, \(characters) characters")
        }
    }

    /// Selections larger than this are not counted on every caret move.
    private static let selectionCountLimit = 200_000
}
