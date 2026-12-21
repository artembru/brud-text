/// How a document is drawn. Both modes show the same characters; rich mode
/// only changes fonts and hides Markdown markers off the line being edited.
public enum EditorMode: Sendable, Equatable {
    case source
    case rich
}
