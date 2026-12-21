/// BrudCore is the one copy of the packages (EditorKit, MarkdownKit, ThemeKit,
/// WorkspaceKit and the grammars) that the app and the Finder preview share.
/// It has no code of its own: the app embeds it, and the preview loads it from
/// the app's Frameworks folder (roadmap P19).
enum BrudCore {}
