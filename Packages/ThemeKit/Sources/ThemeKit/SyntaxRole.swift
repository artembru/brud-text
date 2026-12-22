import AppKit

/// What a piece of code is. Code is the one place with colour (decision
/// 0012); the interface and Markdown text stay monochrome.
public enum SyntaxRole: String, CaseIterable, Sendable {
    case keyword
    case `operator`
    /// A markup tag or a LaTeX command.
    case tag
    /// A function call or something built into the language.
    case call
    case type
    /// A name in a data file or a style sheet: `"title":`, `margin:`.
    case key
    /// A function, type or selector, where it is defined.
    case definition
    case string
    case number
    /// A character written with a backslash.
    case escape
    /// A parameter where a function is defined, or an argument's label.
    case parameter
    /// A markup attribute, a command's flag or a LaTeX environment's name.
    case attribute
    case comment
    case variable
    case punctuation

    /// sRGB hex values: (light appearance, dark appearance), each at least
    /// 4.5:1 on the editor background.
    var hexValues: (light: UInt32, dark: UInt32) {
        switch self {
        case .keyword, .operator, .tag: (0xC2185B, 0xFF5C8D)
        case .call, .type, .key: (0x0B6E85, 0x6FD3E8)
        case .definition: (0x3B7416, 0xA6DB4B)
        case .string: (0x7D5A00, 0xE3D37A)
        case .number, .escape: (0x6F42C1, 0xB79CF5)
        case .parameter, .attribute: (0xAD4A00, 0xF5A04C)
        case .comment: ColorToken.ink3.hexValues
        case .variable, .punctuation: ColorToken.ink.hexValues
        }
    }

    /// The grey used with Syntax Colors off; nil keeps the colour around it.
    var greyToken: ColorToken? {
        switch self {
        case .string, .number, .attribute: .ink2
        case .operator, .tag, .escape, .comment, .punctuation: .ink3
        case .keyword, .call, .type, .key, .definition, .parameter, .variable: nil
        }
    }

    /// Made once: drawing asks for these for every piece of visible code.
    static let colors = Dictionary(uniqueKeysWithValues: allCases.map { role in
        (role, NSColor(light: role.hexValues.light, dark: role.hexValues.dark))
    })
    static let greys = Dictionary(uniqueKeysWithValues: allCases.compactMap { role in
        role.greyToken.map { (role, $0.color) }
    })
}

public extension Theme {
    /// The colour of code with this role; nil keeps the colour around it.
    func color(for role: SyntaxRole) -> NSColor? {
        usesSyntaxColors ? SyntaxRole.colors[role] : SyntaxRole.greys[role]
    }
}
