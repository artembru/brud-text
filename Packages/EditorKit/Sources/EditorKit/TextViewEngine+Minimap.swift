import AppKit

extension TextViewEngine {
    /// The minimap draws from the same text, lines and highlighting.
    func configureMinimap() {
        minimap.textView = textView
        minimap.lineIndex = { [weak self] in self?.lineIndex ?? LineIndex(text: "") }
        minimap.colors = { [weak self] range in
            guard let self, let highlighter else { return [] }
            return highlighter.styledCaptures(in: range, text: textView.string)
                .map { (range: $0.range, color: $0.style.color(in: theme)) }
        }
    }
}
