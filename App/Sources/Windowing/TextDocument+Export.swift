import AppKit
import EditorKit

/// File ▸ Export As: asks where to write, then writes the rendered copy.
extension TextDocument {
    @objc func exportDocument(_ sender: NSMenuItem) {
        let formats = ExportFormat.allCases
        guard formats.indices.contains(sender.tag), let window = windowForSheet else { return }
        let format = formats[sender.tag]
        let panel = NSSavePanel()
        panel.allowedContentTypes = [format.contentType]
        panel.nameFieldStringValue = (displayName as NSString).deletingPathExtension
        panel.directoryURL = fileURL?.deletingLastPathComponent()
        panel.beginSheetModal(for: window) { [weak self] response in
            guard response == .OK, let url = panel.url, let self else { return }
            do {
                try export(as: format, to: url)
            } catch {
                presentError(error, modalFor: window, delegate: nil, didPresent: nil, contextInfo: nil)
            }
        }
    }
}
