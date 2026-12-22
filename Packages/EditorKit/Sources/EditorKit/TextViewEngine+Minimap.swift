import AppKit

extension TextViewEngine {
    /// The minimap draws from the same text, lines and highlighting.
    func configureMinimap() {
        minimap.textView = textView
        minimap.lineIndex = { [weak self] in self?.lineIndex ?? LineIndex(text: "") }
        minimap.colors = { [weak self] range in
            guard let self, let highlighter else { return [] }
            return highlighter.styledCaptures(in: range, text: textView.string)
                .compactMap { capture in capture.style.color(in: theme).map { (range: capture.range, color: $0) } }
        }
    }
}
