import AppKit
import WorkspaceKit

/// Picks groups of formats, then follows macOS's confirmations one by one.
@MainActor
final class DefaultAppWindowController: NSWindowController, NSWindowDelegate {
    private enum Stage {
        case choosing
        case running
        case finished
    }

    private struct Row {
        let checkbox: NSButton
        let changes: [DefaultAppChanges.Change]
    }

    private let changes: DefaultAppChanges
    private var rows: [Row] = []
    private var stage = Stage.choosing
    var isRunning: Bool { stage == .running }
    private let status = NSTextField(wrappingLabelWithString: "")
    private let startButton = NSButton(title: String(localized: "Make Default"), target: nil, action: nil)
    private let closeButton = NSButton(title: String(localized: "Cancel"), target: nil, action: nil)

    init(changes: DefaultAppChanges) {
        self.changes = changes
        let window = NSWindow(contentRect: .zero, styleMask: [.titled, .closable], backing: .buffered, defer: false)
        window.title = String(localized: "Default App")
        window.isReleasedWhenClosed = false
        window.isRestorable = false
        super.init(window: window)
        window.delegate = self
        window.contentView = makeContent()
        updateCount()
        window.setContentSize(window.contentView?.fittingSize ?? .zero)
        window.centerOnScreen()
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { nil }

    private var selected: [DefaultAppChanges.Change] {
        rows.filter { $0.checkbox.state == .on }.flatMap(\.changes)
    }

    private func makeContent() -> NSView {
        let heading = NSTextField(labelWithString: String(localized: "Open these files with Brud Text"))
        heading.font = .boldSystemFont(ofSize: NSFont.systemFontSize)
        let note = secondaryLabel(String(localized: """
        To change one back, select a file in Finder, choose File ▸ Get Info, pick another app under \
        Open with, then click Change All.
        """))
        startButton.target = self
        startButton.action = #selector(start(_:))
        startButton.keyEquivalent = "\r"
        closeButton.target = self
        closeButton.action = #selector(stopOrClose(_:))
        closeButton.keyEquivalent = "\u{1b}"
        let buttons = NSStackView(views: [NSView(), closeButton, startButton])
        let content = NSStackView(views: [heading] + FormatGroup.allCases.map(makeRow) + [status, note, buttons])
        content.orientation = .vertical
        content.alignment = .leading
        content.spacing = Layout.spacing
        content.edgeInsets = NSEdgeInsets(
            top: Layout.margin, left: Layout.margin, bottom: Layout.margin, right: Layout.margin
        )
        for view in [status, note, buttons] {
            view.widthAnchor.constraint(equalToConstant: Layout.textWidth).isActive = true
        }
        return content
    }

    private func makeRow(for group: FormatGroup) -> NSView {
        let pending = changes.pending(in: group)
        let checkbox = NSButton(checkboxWithTitle: group.title, target: self, action: #selector(choose(_:)))
        checkbox.state = pending.isEmpty ? .off : .on
        checkbox.isEnabled = !pending.isEmpty
        rows.append(Row(checkbox: checkbox, changes: pending))
        let formats = secondaryLabel(
            pending.isEmpty
                ? String(localized: "Nothing to change")
                : pending.map(\.format.name).formatted(.list(type: .and))
        )
        formats.widthAnchor.constraint(equalToConstant: Layout.textWidth - Layout.indent).isActive = true
        let indented = NSStackView(views: [formats])
        indented.edgeInsets.left = Layout.indent
        let row = NSStackView(views: [checkbox, indented])
        row.orientation = .vertical
        row.alignment = .leading
        row.spacing = Layout.rowSpacing
        return row
    }

    private func secondaryLabel(_ text: String) -> NSTextField {
        let label = NSTextField(wrappingLabelWithString: text)
        label.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
        label.textColor = .secondaryLabelColor
        label.isSelectable = false
        return label
    }

    @objc private func choose(_: Any?) {
        updateCount()
    }

    private func updateCount() {
        let count = selected.count
        startButton.isEnabled = count > 0
        status.stringValue = switch count {
        case 0: String(localized: "Nothing selected.")
        case 1: String(localized: "macOS will ask you to confirm once.")
        default: String(localized: "macOS will ask you to confirm each type: \(count) times. You can stop part-way.")
        }
    }

    @objc private func start(_: Any?) {
        let selected = selected
        stage = .running
        rows.forEach { $0.checkbox.isEnabled = false }
        startButton.isEnabled = false
        closeButton.title = String(localized: "Stop")
        Task {
            let outcome = await changes.run(selected) { index, change in
                status.stringValue = String(localized: "\(index + 1) of \(selected.count): \(change.format.name)")
            }
            finish(outcome)
        }
    }

    private func finish(_ outcome: DefaultAppChanges.Outcome) {
        stage = .finished
        status.stringValue = Self.summary(of: outcome)
        startButton.isHidden = true
        closeButton.title = String(localized: "Done")
        window?.setContentSize(window?.contentView?.fittingSize ?? .zero)
        // Stopped by closing the window: say what happened all the same.
        if window?.isVisible != true { showWindow(nil) }
    }

    static func summary(of outcome: DefaultAppChanges.Outcome) -> String {
        func list(_ names: [String]) -> String { names.formatted(.list(type: .and)) }
        var lines = [String(localized: "Changed: \(outcome.changed.count).")]
        if !outcome.unchanged.isEmpty {
            lines.append(String(localized: "Not changed: \(list(outcome.unchanged))."))
        }
        if !outcome.notAsked.isEmpty {
            lines.append(String(localized: "Not asked: \(list(outcome.notAsked))."))
        }
        if !outcome.alsoAffected.isEmpty {
            lines.append(String(localized: "macOS also changed the app for: \(list(outcome.alsoAffected))."))
        }
        return lines.joined(separator: "\n")
    }

    @objc private func stopOrClose(_: Any?) {
        guard stage == .running, !changes.isCancelled else { return close() }
        changes.cancel()
        closeButton.title = String(localized: "Close")
        status.stringValue = String(localized: "Stopping. Answer the question macOS has open; no more will follow.")
    }

    func windowWillClose(_: Notification) {
        if stage == .running { changes.cancel() }
    }
}

private enum Layout {
    static let margin: CGFloat = 20
    static let spacing: CGFloat = 12
    static let rowSpacing: CGFloat = 2
    /// Lines the formats up with the checkbox titles.
    static let indent: CGFloat = 20
    static let textWidth: CGFloat = 420
}
