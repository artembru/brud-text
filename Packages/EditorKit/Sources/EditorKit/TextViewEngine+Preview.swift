import Foundation

public extension TextViewEngine {
    /// Shows a file for looking only, as the Finder preview does: Markdown in
    /// rich mode, code with its colours and line numbers, no minimap or caret.
    func showPreview(of text: String, language: EditorLanguage) {
        self.text = text
        self.language = language
        showsMinimap = false
        isEditable = false
        if isRichModeAvailable {
            showsLineNumbers = false
            mode = .rich
        }
        scrollToTop()
    }
}
