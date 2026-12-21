import AppKit
import MarkdownKit
import ThemeKit

/// The menu that opens when "/" is typed at the start of a line or after a
/// space in Markdown. The text view keeps focus: the menu is a panel that
/// never becomes key, and the text view forwards the arrow, Return, Tab and
/// Escape keys to it.
@MainActor
final class SlashMenu: NSObject {
    private weak var textView: NSTextView?
    private let panel: NSPanel
    private let table = NSTableView()
    private var theme: Theme
    /// Where the "/" is, while the menu is open.
    private(set) var slashLocation: Int?
    private var commands: [SlashCommand] = []

    init(textView: NSTextView, theme: Theme) {
        self.textView = textView
        self.theme = theme
        panel = NSPanel(
            contentRect: NSRect(origin: .zero, size: SlashMenuLayout.size),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: true
        )
        super.init()
        buildPanel()
    }

    var isOpen: Bool { slashLocation != nil }

    func apply(_ theme: Theme) {
        self.theme = theme
        panel.backgroundColor = theme.backgroundColor
    }

    /// Opens the menu for a "/" just typed at `location`, if it is placed
    /// where a block can start.
    func slashTyped(at location: Int) {
        guard let textView else { return }
        let text = textView.string as NSString
        let before = location == 0 ? 0x0A : text.character(at: location - 1)
        guard [0x0A, 0x0D, 0x20, 0x09].contains(before), !textView.hasMarkedText(),
              textView.selectedRanges.count == 1
        else { return }
        slashLocation = location
        update()
    }

    /// Follows the typed query; closes when the cursor leaves it.
    func textOrSelectionChanged() {
        guard let slashLocation, let textView else { return }
        let text = textView.string as NSString
        let caret = textView.selectedRange()
        guard caret.length == 0, caret.location > slashLocation, slashLocation < text.length,
              text.character(at: slashLocation) == 0x2F // "/"
        else { return close() }
        let query = text.substring(with: NSRange(
            location: slashLocation + 1,
            length: caret.location - slashLocation - 1
        ))
        if query.contains(where: \.isNewline) || (query.hasSuffix(" ") && SlashCommand.matching(query).isEmpty) {
            return close()
        }
        update()
    }

    /// Handles a key the text view would otherwise act on. Returns true when
    /// the menu used it.
    func handle(_ selector: Selector) -> Bool {
        // While nothing matches, the list is hidden and keys act as usual.
        guard isOpen, panel.isVisible else { return false }
        switch selector {
        case #selector(NSResponder.moveDown(_:)): moveSelection(by: 1)
        case #selector(NSResponder.moveUp(_:)): moveSelection(by: -1)
        case #selector(NSResponder.insertNewline(_:)), #selector(NSResponder.insertTab(_:)): accept()
        case #selector(NSResponder.cancelOperation(_:)): close()
        default: return false
        }
        return true
    }

    func close() {
        slashLocation = nil
        hideList()
    }

    /// Hides the list but keeps following the "/": a Backspace that makes
    /// the query match again brings the list back.
    private func hideList() {
        if let parent = panel.parent { parent.removeChildWindow(panel) }
        panel.orderOut(nil)
    }

    /// Replaces "/query" with the chosen block as one undoable edit.
    func accept(row: Int? = nil) {
        guard let slashLocation, let textView, commands.indices.contains(row ?? table.selectedRow) else {
            return close()
        }
        let command = commands[row ?? table.selectedRow]
        let range = NSRange(location: slashLocation, length: textView.selectedRange().location - slashLocation)
        let insertion = command.insertion()
        close()
        guard textView.shouldChangeText(in: range, replacementString: insertion.text) else { return }
        textView.replaceCharacters(in: range, with: insertion.text)
        textView.didChangeText()
        textView.setSelectedRange(NSRange(location: slashLocation + insertion.cursor, length: 0))
    }

    private func update() {
        guard let slashLocation, let textView else { return }
        let caret = textView.selectedRange().location
        let query = (textView.string as NSString)
            .substring(with: NSRange(location: slashLocation + 1, length: max(0, caret - slashLocation - 1)))
        commands = SlashCommand.matching(query)
        guard !commands.isEmpty else { return hideList() }
        table.reloadData()
        table.selectRowIndexes([0], byExtendingSelection: false)
        show(below: NSRange(location: slashLocation, length: 1))
    }

    private func show(below range: NSRange) {
        guard let textView, let window = textView.window else { return }
        let line = textView.firstRect(forCharacterRange: range, actualRange: nil)
        let rows = CGFloat(commands.count) * (SlashMenuLayout.rowHeight + table.intercellSpacing.height)
        let height = min(rows + SlashMenuLayout.padding * 2, SlashMenuLayout.size.height)
        var origin = NSPoint(x: line.minX, y: line.minY - height - 4)
        if let screen = window.screen?.visibleFrame, origin.y < screen.minY {
            origin.y = line.maxY + 4 // no room below: open above the line
        }
        panel.setFrame(
            NSRect(origin: origin, size: NSSize(width: SlashMenuLayout.size.width, height: height)),
            display: true
        )
        if panel.parent == nil { window.addChildWindow(panel, ordered: .above) }
        panel.orderFront(nil)
    }

    private func moveSelection(by offset: Int) {
        let row = min(max(table.selectedRow + offset, 0), commands.count - 1)
        table.selectRowIndexes([row], byExtendingSelection: false)
        table.scrollRowToVisible(row)
    }

    private func buildPanel() {
        panel.isFloatingPanel = true
        panel.hasShadow = true
        panel.becomesKeyOnlyIfNeeded = true
        panel.backgroundColor = theme.backgroundColor
        let column = NSTableColumn(identifier: SlashMenuLayout.column)
        table.addTableColumn(column)
        table.headerView = nil
        table.rowHeight = SlashMenuLayout.rowHeight
        table.backgroundColor = .clear
        table.style = .plain
        table.dataSource = self
        table.delegate = self
        table.target = self
        table.action = #selector(clickedRow)
        table.refusesFirstResponder = true
        let scrollView = NSScrollView()
        scrollView.documentView = table
        scrollView.drawsBackground = false
        scrollView.hasVerticalScroller = true
        scrollView.autohidesScrollers = true
        // Padding around the list, outside the scroll view, so the first
        // row's highlight never touches the popup's edge.
        let container = NSView()
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(scrollView)
        let padding = SlashMenuLayout.padding
        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: container.topAnchor, constant: padding),
            scrollView.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -padding),
            scrollView.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: padding),
            scrollView.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -padding),
        ])
        panel.contentView = container
        panel.contentView?.wantsLayer = true
        panel.contentView?.layer?.cornerRadius = 8
    }

    @objc private func clickedRow() {
        accept(row: table.clickedRow)
    }
}

extension SlashMenu: NSTableViewDataSource, NSTableViewDelegate {
    func tableView(_: NSTableView, rowViewForRow _: Int) -> NSTableRowView? {
        SelectionRowView()
    }

    func numberOfRows(in _: NSTableView) -> Int {
        commands.count
    }

    func tableView(_ tableView: NSTableView, viewFor _: NSTableColumn?, row: Int) -> NSView? {
        let cell = tableView.makeView(withIdentifier: SlashMenuLayout.cell, owner: self) as? NSTableCellView
            ?? makeCell()
        cell.textField?.stringValue = commands[row].title
        cell.textField?.textColor = theme.textColor
        return cell
    }

    /// A label centred vertically in its row.
    private func makeCell() -> NSTableCellView {
        let cell = NSTableCellView()
        cell.identifier = SlashMenuLayout.cell
        let label = NSTextField(labelWithString: "")
        label.font = .systemFont(ofSize: 13)
        label.translatesAutoresizingMaskIntoConstraints = false
        cell.addSubview(label)
        cell.textField = label
        NSLayoutConstraint.activate([
            label.leadingAnchor.constraint(equalTo: cell.leadingAnchor, constant: SlashMenuLayout.textInset),
            label.trailingAnchor.constraint(
                lessThanOrEqualTo: cell.trailingAnchor,
                constant: -SlashMenuLayout.textInset
            ),
            label.centerYAnchor.constraint(equalTo: cell.centerYAnchor),
        ])
        return cell
    }
}

private enum SlashMenuLayout {
    static let size = NSSize(width: 220, height: 300)
    static let rowHeight: CGFloat = 26
    static let padding: CGFloat = 5
    static let textInset: CGFloat = 8
    static let column = NSUserInterfaceItemIdentifier("command")
    static let cell = NSUserInterfaceItemIdentifier("commandCell")
}
