import AppKit
import EditorKit
import ThemeKit

/// "Live Preview" with an on/off switch, in the title bar. Shown only for
/// Markdown; the whole control is one click target, and ⇧⌘M does the same.
/// Drawn here rather than with the system switch, which takes the accent
/// colour; the brand is grey only.
final class ModeToggleView: NSView {
    var onSelect: ((EditorMode) -> Void)?
    private(set) var isOn = false

    private let label = NSTextField(labelWithString: String(localized: "Live Preview"))

    override init(frame: NSRect) {
        super.init(frame: frame)
        label.font = .systemFont(ofSize: ModeToggleLayout.fontSize)
        label.textColor = ColorToken.ink2.color
        label.translatesAutoresizingMaskIntoConstraints = false
        addSubview(label)
        NSLayoutConstraint.activate([
            label.leadingAnchor.constraint(equalTo: leadingAnchor),
            label.centerYAnchor.constraint(equalTo: centerYAnchor),
        ])
        toolTip = String(localized: "Live Preview (⇧⌘M)")
        setAccessibilityElement(true)
        setAccessibilityRole(.checkBox)
        setAccessibilityLabel(String(localized: "Live Preview"))
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        nil
    }

    override var mouseDownCanMoveWindow: Bool { false }

    /// Label, gap and switch.
    override var intrinsicContentSize: NSSize {
        NSSize(
            width: label.intrinsicContentSize.width + ModeToggleLayout.gap + ModeToggleLayout.switchSize.width,
            height: ModeToggleLayout.target
        )
    }

    func update(mode: EditorMode, isAvailable: Bool) {
        isHidden = !isAvailable
        isOn = mode == .rich
        setAccessibilityValue(isOn)
        needsDisplay = true
    }

    override func mouseDown(with _: NSEvent) {
        onSelect?(isOn ? .source : .rich)
    }

    override func accessibilityPerformPress() -> Bool {
        onSelect?(isOn ? .source : .rich)
        return true
    }

    override func draw(_: NSRect) {
        let size = ModeToggleLayout.switchSize
        let track = NSRect(
            x: bounds.maxX - size.width,
            y: bounds.midY - size.height / 2,
            width: size.width,
            height: size.height
        )
        (isOn ? ColorToken.ink2.color : ColorToken.selection.color).setFill()
        NSBezierPath(roundedRect: track, xRadius: size.height / 2, yRadius: size.height / 2).fill()
        let inset: CGFloat = 2
        let knobSize = size.height - inset * 2
        let knob = NSRect(
            x: isOn ? track.maxX - inset - knobSize : track.minX + inset,
            y: track.minY + inset,
            width: knobSize,
            height: knobSize
        )
        // Off: a grey knob, visible on the light track in both appearances.
        (isOn ? ColorToken.background.color : ColorToken.ink3.color).setFill()
        NSBezierPath(ovalIn: knob).fill()
    }
}

enum ModeToggleLayout {
    /// The control's height: the smallest click target (design checklist).
    static let target: CGFloat = 24
    static let switchSize = NSSize(width: 26, height: 15)
    static let gap: CGFloat = 6
    static let fontSize: CGFloat = 12
}
