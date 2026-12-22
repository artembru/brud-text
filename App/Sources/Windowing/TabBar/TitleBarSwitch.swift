import AppKit
import ThemeKit

/// A label with an on/off switch, in the title bar: Live Preview for Markdown,
/// Syntax Colors for code, nothing for plain text. The whole control is one
/// click target. Drawn here rather than with the system switch, which takes
/// the accent colour; the brand is grey only.
final class TitleBarSwitch: NSView {
    @MainActor
    enum Purpose: CaseIterable {
        case livePreview
        case syntaxColors

        var title: String {
            switch self {
            case .livePreview: String(localized: "Live Preview")
            case .syntaxColors: SettingToggle.syntaxColors.title
            }
        }

        var toolTip: String {
            switch self {
            case .livePreview: String(localized: "Live Preview (⇧⌘M)")
            case .syntaxColors: String(localized: "Syntax Colors (⌃⌘C)")
            }
        }
    }

    /// Called with the state the click asks for.
    var onToggle: ((Purpose, Bool) -> Void)?
    private(set) var purpose: Purpose?
    private(set) var isOn = false

    private let label = TitleBarSwitch.makeLabel("")
    /// Room for the longest label, so the tabs beside the switch stay put
    /// when the next tab shows the other one.
    private let widestLabel = Purpose.allCases.map { makeLabel($0.title).intrinsicContentSize.width }.max() ?? 0

    override init(frame: NSRect) {
        super.init(frame: frame)
        label.translatesAutoresizingMaskIntoConstraints = false
        addSubview(label)
        NSLayoutConstraint.activate([
            label.trailingAnchor.constraint(
                equalTo: trailingAnchor,
                constant: -(TitleBarSwitchLayout.switchSize.width + TitleBarSwitchLayout.gap)
            ),
            label.centerYAnchor.constraint(equalTo: centerYAnchor),
        ])
        isHidden = true
        setAccessibilityElement(true)
        setAccessibilityRole(.checkBox)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        nil
    }

    private static func makeLabel(_ title: String) -> NSTextField {
        let label = NSTextField(labelWithString: title)
        label.font = .systemFont(ofSize: TitleBarSwitchLayout.fontSize)
        label.textColor = ColorToken.ink2.color
        return label
    }

    override var mouseDownCanMoveWindow: Bool { false }

    /// Label, gap and switch.
    override var intrinsicContentSize: NSSize {
        NSSize(
            width: widestLabel + TitleBarSwitchLayout.gap + TitleBarSwitchLayout.switchSize.width,
            height: TitleBarSwitchLayout.target
        )
    }

    /// Shows the switch for one purpose, or hides it when there is none.
    func update(purpose: Purpose?, isOn: Bool) {
        self.purpose = purpose
        self.isOn = isOn
        isHidden = purpose == nil
        label.stringValue = purpose?.title ?? ""
        toolTip = purpose?.toolTip
        setAccessibilityLabel(purpose?.title)
        setAccessibilityValue(isOn)
        needsDisplay = true
    }

    private func toggle() {
        guard let purpose else { return }
        onToggle?(purpose, !isOn)
    }

    override func mouseDown(with _: NSEvent) {
        toggle()
    }

    override func accessibilityPerformPress() -> Bool {
        toggle()
        return true
    }

    override func draw(_: NSRect) {
        let size = TitleBarSwitchLayout.switchSize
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

enum TitleBarSwitchLayout {
    /// The control's height: the smallest click target (design checklist).
    static let target: CGFloat = 24
    static let switchSize = NSSize(width: 26, height: 15)
    static let gap: CGFloat = 6
    static let fontSize: CGFloat = 12
}
