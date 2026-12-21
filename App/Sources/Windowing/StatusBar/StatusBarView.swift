import AppKit
import ThemeKit

/// A quiet line under the editor: counts on the left; position, language,
/// encoding and line endings on the right.
final class StatusBarView: NSView {
    private let counts = StatusBarView.label()
    private let details = StatusBarView.label()

    override init(frame: NSRect) {
        super.init(frame: frame)
        details.alignment = .right
        for label in [counts, details] {
            label.translatesAutoresizingMaskIntoConstraints = false
            addSubview(label)
        }
        NSLayoutConstraint.activate([
            heightAnchor.constraint(equalToConstant: StatusBarLayout.height),
            counts.leadingAnchor.constraint(equalTo: leadingAnchor, constant: StatusBarLayout.inset),
            counts.centerYAnchor.constraint(equalTo: centerYAnchor),
            details.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -StatusBarLayout.inset),
            details.centerYAnchor.constraint(equalTo: centerYAnchor),
            details.leadingAnchor.constraint(
                greaterThanOrEqualTo: counts.trailingAnchor,
                constant: StatusBarLayout.inset
            ),
        ])
        counts.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        nil
    }

    var countsText: String {
        get { counts.stringValue }
        set { counts.stringValue = newValue }
    }

    var detailsText: String {
        get { details.stringValue }
        set { details.stringValue = newValue }
    }

    override func draw(_: NSRect) {
        // A hairline separates the bar from the text, in the brand's grey.
        ColorToken.selection.color.setFill()
        NSRect(x: 0, y: bounds.height - 1, width: bounds.width, height: 1).fill()
    }

    private static func label() -> NSTextField {
        let label = NSTextField(labelWithString: "")
        label.font = .systemFont(ofSize: StatusBarLayout.fontSize)
        label.textColor = ColorToken.ink3.color
        label.lineBreakMode = .byTruncatingTail
        return label
    }
}

enum StatusBarLayout {
    static let height: CGFloat = 24
    static let inset: CGFloat = 12
    static let fontSize: CGFloat = 11
    /// Counting waits for a pause in typing.
    static let countDelay: TimeInterval = 0.3
}
