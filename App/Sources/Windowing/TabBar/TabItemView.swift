import AppKit
import ThemeKit

/// One tab in the tab strip: the file name, a thin underline when it is the
/// tab in front, and a small close button. A dot stands in for the close
/// button while the file has unsaved changes, until the pointer is over it.
/// Nothing animates: tabs are switched many times a day.
final class TabItemView: NSView {
    private let label = NSTextField(labelWithString: "")
    private let closeButton = NSButton()
    private var trackingArea: NSTrackingArea?
    private var isHovered = false { didSet { refresh() } }

    var title = "" { didSet { label.stringValue = title; setAccessibilityTitle(title) } }
    var isSelected = false { didSet { refresh() } }
    var isEdited = false { didSet { refresh() } }

    var onSelect: (() -> Void)?
    var onClose: (() -> Void)?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        label.font = .systemFont(ofSize: TabBarLayout.fontSize)
        label.lineBreakMode = .byTruncatingMiddle
        label.cell?.truncatesLastVisibleLine = true
        label.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        closeButton.isBordered = false
        closeButton.imagePosition = .imageOnly
        closeButton.image = Self.closeImage
        closeButton.target = self
        closeButton.action = #selector(closeClicked)
        closeButton.setAccessibilityLabel(String(localized: "Close tab"))
        for view in [label, closeButton] {
            view.translatesAutoresizingMaskIntoConstraints = false
            addSubview(view)
        }
        NSLayoutConstraint.activate([
            label.leadingAnchor.constraint(equalTo: leadingAnchor, constant: TabBarLayout.horizontalPadding),
            label.centerYAnchor.constraint(equalTo: centerYAnchor),
            closeButton.leadingAnchor.constraint(greaterThanOrEqualTo: label.trailingAnchor, constant: 6),
            closeButton.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -TabBarLayout.closeInset),
            closeButton.centerYAnchor.constraint(equalTo: centerYAnchor),
            // The glyph is small; the button around it is a comfortable target.
            closeButton.widthAnchor.constraint(equalToConstant: TabBarLayout.closeTarget),
            closeButton.heightAnchor.constraint(equalToConstant: TabBarLayout.closeTarget),
        ])
        setAccessibilityElement(true)
        setAccessibilityRole(.radioButton)
        refresh()
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        nil
    }

    override func draw(_: NSRect) {
        guard isSelected else { return }
        ColorToken.ink.color.setFill()
        NSRect(
            x: TabBarLayout.underlineInset,
            y: 0,
            width: bounds.width - 2 * TabBarLayout.underlineInset,
            height: TabBarLayout.underlineHeight
        ).fill()
    }

    override var isFlipped: Bool { false }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let trackingArea { removeTrackingArea(trackingArea) }
        let area = NSTrackingArea(
            rect: bounds,
            options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
            owner: self
        )
        addTrackingArea(area)
        trackingArea = area
    }

    override func mouseEntered(with _: NSEvent) { isHovered = true }
    override func mouseExited(with _: NSEvent) { isHovered = false }

    override var mouseDownCanMoveWindow: Bool { false }

    /// A tab of a window behind can be selected or dragged with one press.
    override func acceptsFirstMouse(for _: NSEvent?) -> Bool { true }

    /// The tab as it looks now on a small raised surface, to drag around.
    func dragImage() -> NSImage {
        let image = NSImage(size: bounds.size)
        guard let tab = bitmapImageRepForCachingDisplay(in: bounds) else { return image }
        cacheDisplay(in: bounds, to: tab)
        image.lockFocus()
        effectiveAppearance.performAsCurrentDrawingAppearance {
            let surface = NSBezierPath(
                roundedRect: bounds.insetBy(dx: 0.5, dy: 0.5),
                xRadius: TabDragLayout.imageCornerRadius,
                yRadius: TabDragLayout.imageCornerRadius
            )
            ColorToken.background.color.setFill()
            surface.fill()
            ColorToken.selection.color.setStroke()
            surface.stroke()
            // Over the surface; the plain draw(in:) would replace it.
            tab.draw(
                in: bounds, from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil
            )
        }
        image.unlockFocus()
        return image
    }

    override func mouseDown(with event: NSEvent) {
        // A click selects at once; a drag is handled by the strip.
        if event.clickCount == 1 { onSelect?() }
        superview?.mouseDown(with: event)
    }

    /// The middle button closes a tab, as in browsers.
    override func otherMouseUp(with event: NSEvent) {
        if event.buttonNumber == 2 { onClose?() } else { super.otherMouseUp(with: event) }
    }

    override func accessibilityPerformPress() -> Bool {
        onSelect?()
        return true
    }

    override func accessibilityValue() -> Any? { isSelected }

    @objc private func closeClicked() {
        onClose?()
    }

    private func refresh() {
        label.textColor = isSelected || isHovered ? ColorToken.ink.color : ColorToken.ink3.color
        let showsDot = isEdited && !isHovered
        closeButton.image = showsDot ? Self.editedImage : Self.closeImage
        closeButton.isHidden = !(isSelected || isHovered || isEdited)
        closeButton.contentTintColor = ColorToken.ink3.color
        closeButton.toolTip = isEdited ? String(localized: "Unsaved changes") : nil
        needsDisplay = true
    }

    private static let closeImage = NSImage(
        systemSymbolName: "xmark",
        accessibilityDescription: String(localized: "Close tab")
    )?.withSymbolConfiguration(.init(pointSize: TabBarLayout.closeGlyph, weight: .regular))

    private static let editedImage = NSImage(
        systemSymbolName: "circle.fill",
        accessibilityDescription: String(localized: "Unsaved changes")
    )?.withSymbolConfiguration(.init(pointSize: TabBarLayout.editedGlyph, weight: .regular))
}
