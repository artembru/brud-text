import AppKit
import EditorKit

/// File ▸ Print, and saving automatically.
extension TextDocument {
    /// Prints what Export as PDF writes: rich Markdown, or code with colours.
    override func printOperation(withSettings printSettings: [NSPrintInfo.AttributeKey: Any]) throws
        -> NSPrintOperation
    {
        guard let editor else { throw DocumentError.notText(fileName: displayName ?? "") }
        let printInfo = printInfo.copy() as? NSPrintInfo ?? NSPrintInfo()
        printInfo.dictionary().addEntries(from: printSettings)
        let operation = try DocumentExport.printOperation(for: editor.exportDocument(), printInfo: printInfo)
        operation.jobTitle = displayName
        return operation
    }

    /// With File ▸ Save Automatically on, an edited file saves itself a
    /// moment after typing stops. Untitled notes are left to the session.
    func scheduleAutomaticSave() {
        guard SettingsController.shared.settings.savesAutomatically, fileURL != nil,
              !automaticSaveScheduled else { return }
        automaticSaveScheduled = true
        DispatchQueue.main.asyncAfter(deadline: .now() + SavingTiming.automaticSaveDelay) { [weak self] in
            guard let self else { return }
            automaticSaveScheduled = false
            saveAutomaticallyNow()
        }
    }

    func saveAutomaticallyNow() {
        guard let fileURL, let fileType, isDocumentEdited else { return }
        save(to: fileURL, ofType: fileType, for: .saveOperation) { [weak self] error in
            if let error { self?.presentError(error) }
        }
    }
}

enum SavingTiming {
    /// How long after the last change a file saves itself.
    static let automaticSaveDelay: TimeInterval = 2
}
