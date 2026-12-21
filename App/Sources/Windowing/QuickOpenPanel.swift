import AppKit
import ThemeKit
import WorkspaceKit

/// File ▸ Quick Open (⌘P): type part of a path, pick with the arrow keys,
/// open with Return. Searches the open folder's index.
final class QuickOpenPanel: NSPanel {
    private let searchField = NSSearchField()
    private let resultsView = NSTableView()
    private var results: [String] = []
    private var index: FileIndex?

    init() {
        super.init(
            contentRect: NSRect(origin: .zero, size: QuickOpenLayout.size),
            styleMask: [.titled, .fullSizeContentView],
            backing: .buffered,
            defer: true
        )
        titleVisibility = .hidden
        titlebarAppearsTransparent = true
        isMovableByWindowBackground = true
        hidesOnDeactivate = true
        backgroundColor = ColorToken.background.color
        buildContent()
    }

    override var canBecomeKey: Bool { true }

    /// Shows the panel near the top of `window` with a fresh search.
    func show(index: FileIndex, over window: NSWindow?) {
        self.index = index
        searchField.stringValue = ""
        updateResults()
        if let frame = window?.frame {
            setFrameOrigin(NSPoint(
                x: frame.midX - QuickOpenLayout.size.width / 2,
                y: frame.maxY - QuickOpenLayout.size.height - QuickOpenLayout.topOffset
            ))
        } else {
            center()
        }
        makeKeyAndOrderFront(nil)
        makeFirstResponder(searchField)
    }

    override func resignKey() {
        super.resignKey()
        orderOut(nil)
    }

    override func cancelOperation(_: Any?) {
        orderOut(nil)
    }

    private func buildContent() {
        searchField.placeholderString = String(localized: "Type a file name…")
        searchField.font = .systemFont(ofSize: QuickOpenLayout.searchFontSize)
        searchField.focusRingType = .none
        searchField.delegate = self

        let column = NSTableColumn(identifier: QuickOpenLayout.column)
        resultsView.addTableColumn(column)
        resultsView.headerView = nil
        resultsView.backgroundColor = ColorToken.background.color
        resultsView.dataSource = self
        resultsView.delegate = self
        resultsView.doubleAction = #selector(openSelection)
        resultsView.target = self
        let scrollView = NSScrollView()
        scrollView.documentView = resultsView
        scrollView.hasVerticalScroller = true
        scrollView.drawsBackground = false

        let stack = NSStackView(views: [searchField, scrollView])
        stack.orientation = .vertical
        stack.edgeInsets = NSEdgeInsets(top: 28, left: 12, bottom: 12, right: 12)
        stack.spacing = 8
        contentView = stack
    }

    private func updateResults() {
        results = FuzzyMatcher.best(
            searchField.stringValue,
            in: index?.relativePaths ?? [],
            limit: QuickOpenLayout.resultLimit
        )
        resultsView.reloadData()
        if !results.isEmpty { resultsView.selectRowIndexes([0], byExtendingSelection: false) }
    }

    @objc private func openSelection() {
        guard let index, results.indices.contains(resultsView.selectedRow) else { return }
        let url = index.root.appending(path: results[resultsView.selectedRow])
        orderOut(nil)
        NSDocumentController.shared.openDocument(withContentsOf: url, display: true) { _, _, error in
            if let error { NSApp.presentError(error) }
        }
    }

    private func moveSelection(by offset: Int) {
        guard !results.isEmpty else { return }
        let row = min(max(resultsView.selectedRow + offset, 0), results.count - 1)
        resultsView.selectRowIndexes([row], byExtendingSelection: false)
        resultsView.scrollRowToVisible(row)
    }
}

extension QuickOpenPanel: NSSearchFieldDelegate {
    /// Every change to the search text, however it was made, updates the list.
    func controlTextDidChange(_: Notification) {
        updateResults()
    }

    func control(_: NSControl, textView _: NSTextView, doCommandBy selector: Selector) -> Bool {
        switch selector {
        case #selector(NSResponder.moveDown(_:)): moveSelection(by: 1)
        case #selector(NSResponder.moveUp(_:)): moveSelection(by: -1)
        case #selector(NSResponder.insertNewline(_:)): openSelection()
        case #selector(NSResponder.cancelOperation(_:)): orderOut(nil)
        default: return false
        }
        return true
    }
}

extension QuickOpenPanel: NSTableViewDataSource, NSTableViewDelegate {
    func tableView(_: NSTableView, rowViewForRow _: Int) -> NSTableRowView? {
        SelectionRowView()
    }

    func numberOfRows(in _: NSTableView) -> Int {
        results.count
    }

    func tableView(_ tableView: NSTableView, viewFor _: NSTableColumn?, row: Int) -> NSView? {
        let label = tableView.makeView(withIdentifier: QuickOpenLayout.cell, owner: self) as? NSTextField
            ?? NSTextField(labelWithString: "")
        label.identifier = QuickOpenLayout.cell
        label.lineBreakMode = .byTruncatingHead
        let path = results[row] as NSString
        let text = NSMutableAttributedString(
            string: path.lastPathComponent,
            attributes: [.foregroundColor: ColorToken.ink.color]
        )
        let folder = path.deletingLastPathComponent
        if !folder.isEmpty {
            text.append(NSAttributedString(
                string: "  " + folder,
                attributes: [.foregroundColor: ColorToken.ink3.color]
            ))
        }
        label.attributedStringValue = text
        return label
    }
}

private enum QuickOpenLayout {
    static let size = NSSize(width: 560, height: 360)
    static let topOffset: CGFloat = 80
    static let searchFontSize: CGFloat = 16
    static let resultLimit = 50
    static let column = NSUserInterfaceItemIdentifier("path")
    static let cell = NSUserInterfaceItemIdentifier("pathCell")
}
