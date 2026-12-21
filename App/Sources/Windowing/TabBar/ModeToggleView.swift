import AppKit
import EditorKit
import ThemeKit

/// Rich or source, one click away in the title bar. Shown only for
/// Markdown; the current mode is in full ink, the other in the light grey.
final class ModeToggleView: NSView {
    var onSelect: ((EditorMode) -> Void)?

    private let richButton = ModeToggleView.button(
        symbol: "text.alignleft",
        tip: String(localized: "Rich mode (⇧⌘M)")
    )
    private let sourceButton = ModeToggleView.button(
        symbol: "chevron.left.forwardslash.chevron.right",
        tip: String(localized: "Source mode (⇧⌘M)")
    )

    override init(frame: NSRect) {
        super.init(frame: frame)
        richButton.target = self
        richButton.action = #selector(selectRich)
        sourceButton.target = self
        sourceButton.action = #selector(selectSource)
        let stack = NSStackView(views: [richButton, sourceButton])
        stack.spacing = 0
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor),
            stack.centerYAnchor.constraint(equalTo: centerYAnchor),
        ])
        setAccessibilityElement(true)
        setAccessibilityRole(.radioGroup)
        setAccessibilityLabel(String(localized: "View"))
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        nil
    }

    override var mouseDownCanMoveWindow: Bool { false }

    func update(mode: EditorMode, isAvailable: Bool) {
        isHidden = !isAvailable
        richButton.contentTintColor = mode == .rich ? ColorToken.ink.color : ColorToken.ink3.color
        sourceButton.contentTintColor = mode == .source ? ColorToken.ink.color : ColorToken.ink3.color
        richButton.setAccessibilityValue(mode == .rich)
        sourceButton.setAccessibilityValue(mode == .source)
    }

    @objc private func selectRich() {
        onSelect?(.rich)
    }

    @objc private func selectSource() {
        onSelect?(.source)
    }

    /// A borderless glyph button with a 24-point target (design checklist).
    private static func button(symbol: String, tip: String) -> NSButton {
        let button = NSButton()
        button.isBordered = false
        button.image = NSImage(systemSymbolName: symbol, accessibilityDescription: tip)?
            .withSymbolConfiguration(.init(pointSize: 12, weight: .medium))
        button.imagePosition = .imageOnly
        button.toolTip = tip
        button.translatesAutoresizingMaskIntoConstraints = false
        button.widthAnchor.constraint(equalToConstant: ModeToggleLayout.target).isActive = true
        button.heightAnchor.constraint(equalToConstant: ModeToggleLayout.target).isActive = true
        return button
    }
}

enum ModeToggleLayout {
    static let target: CGFloat = 24
    static let width = target * 2
}
