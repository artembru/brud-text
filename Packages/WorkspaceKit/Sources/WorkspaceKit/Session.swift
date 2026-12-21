import Foundation

/// What is open when the app quits or is interrupted: every tab in order,
/// with unsaved text, so nothing typed is lost between launches.
public struct Session: Codable, Equatable, Sendable {
    /// Bumped on every change to this format, with a tested migration.
    /// History: 1 = tabs only; 2 = adds `folderPath`, the sidebar's folder.
    public static let currentFormatVersion = 2

    public var formatVersion = Session.currentFormatVersion
    public var documents: [SessionDocument]
    /// The folder open in the sidebar, if any. Absent in format 1.
    public var folderPath: String?

    public init(documents: [SessionDocument], folderPath: String? = nil) {
        self.documents = documents
        self.folderPath = folderPath
    }
}

public struct SessionDocument: Codable, Equatable, Sendable {
    public var id: UUID
    /// The file on disk; nil for a document that was never saved.
    public var filePath: String?
    /// True when the tab had changes not yet saved to its file. The text is
    /// then stored beside the session, never in the session file itself.
    public var hasUnsavedText: Bool
    public var selectionLocation: Int
    public var selectionLength: Int

    public init(id: UUID, filePath: String?, hasUnsavedText: Bool, selectionLocation: Int, selectionLength: Int) {
        self.id = id
        self.filePath = filePath
        self.hasUnsavedText = hasUnsavedText
        self.selectionLocation = selectionLocation
        self.selectionLength = selectionLength
    }
}
