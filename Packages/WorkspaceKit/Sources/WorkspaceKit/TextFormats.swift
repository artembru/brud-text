import Foundation

/// A file format Brud Text can be made the default app for. Its file type is
/// whatever macOS says the extension is, so nothing is assumed about the Mac.
public struct TextFormat: Equatable, Sendable {
    public let name: String
    let fileExtension: String

    init(_ name: String, _ fileExtension: String) {
        self.name = name
        self.fileExtension = fileExtension
    }
}

/// The formats offered together, as the person sees them.
public enum FormatGroup: CaseIterable, Sendable {
    case text
    case latex
    case data
    case code
    case otherCode

    public var title: String {
        switch self {
        case .text: String(localized: "Markdown and text")
        case .latex: "LaTeX"
        case .data: String(localized: "Config and data")
        case .code: String(localized: "Code")
        case .otherCode: String(localized: "More code, shown without colours")
        }
    }

    /// Left out on purpose: HTML and SVG (the browser's), `.ts` (macOS takes it
    /// for video), CSV and TSV (spreadsheets), RTF and property lists, and
    /// `.command` and `.tool`, which run when opened. Go, Rust and others have
    /// no file type in macOS.
    public var formats: [TextFormat] {
        switch self {
        case .text:
            [TextFormat("Markdown", "md"), TextFormat(String(localized: "Plain text"), "txt"),
             TextFormat(String(localized: "Logs"), "log")]
        case .latex:
            [TextFormat("TeX", "tex"), TextFormat("LTX", "ltx"), TextFormat("STY", "sty"), TextFormat("CLS", "cls")]
        case .data:
            [TextFormat("JSON", "json"), TextFormat("YAML", "yaml"), TextFormat("TOML", "toml"),
             TextFormat("XML", "xml"), TextFormat("INI", "ini")]
        case .code:
            [TextFormat("CSS", "css"), TextFormat("JavaScript", "js"), TextFormat("TSX", "tsx"),
             TextFormat("Python", "py"), TextFormat("Shell", "sh"), TextFormat("Bash", "bash"),
             TextFormat("Zsh", "zsh"), TextFormat("Swift", "swift")]
        case .otherCode:
            [TextFormat("C", "c"), TextFormat(String(localized: "C headers"), "h"), TextFormat("C++", "cpp"),
             TextFormat(String(localized: "C++ headers"), "hpp"), TextFormat("Objective-C", "m"),
             TextFormat("Objective-C++", "mm"), TextFormat("Java", "java"), TextFormat("Ruby", "rb"),
             TextFormat("PHP", "php"), TextFormat("Perl", "pl"), TextFormat("R", "r"), TextFormat("SQL", "sql"),
             TextFormat(String(localized: "Patches"), "diff")]
        }
    }
}

/// A file type as macOS declares it.
public struct FileType: Equatable, Sendable {
    public let identifier: String
    public let supertypes: Set<String>
    /// Made up by macOS for an extension nothing declares.
    public let isDynamic: Bool

    public init(identifier: String, supertypes: Set<String>, isDynamic: Bool) {
        self.identifier = identifier
        self.supertypes = supertypes
        self.isDynamic = isDynamic
    }

    /// Whether Brud Text may become its default app. Checked on the type macOS
    /// reports, because another app can redefine what an extension means.
    var isAllowed: Bool {
        !isDynamic && supertypes.contains("public.text") && !Self.broad.contains(identifier)
            && supertypes.union([identifier]).isDisjoint(with: Self.leftOut)
    }

    /// Parents of many formats, the left-out ones included.
    private static let broad: Set<String> = [
        "public.data", "public.content", "public.text", "public.source-code", "public.script",
    ]

    /// Types that stay with their own apps, each with all its subtypes.
    static let leftOut: Set<String> = [
        "public.html", "public.svg-image", "public.audiovisual-content", "public.delimited-values-text",
        "public.comma-separated-values-text", "public.tab-separated-values-text", "public.rtf",
        "com.apple.property-list", "com.apple.terminal.shell-script",
    ]
}
