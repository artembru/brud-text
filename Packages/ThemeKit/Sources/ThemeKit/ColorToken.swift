import AppKit

/// The brand's monochrome colour tokens (docs/brand/README.md), each with a
/// light and a dark value. Emphasis comes from darkness, never from hue; only
/// code has colours (`SyntaxRole`).
public enum ColorToken: CaseIterable, Sendable {
    /// Main text.
    case ink
    /// Secondary text.
    case ink2
    /// Tertiary text: line numbers, markers.
    case ink3
    /// Window and editor background.
    case background
    /// Selected text background and other raised surfaces.
    case selection

    /// sRGB hex values: (light appearance, dark appearance).
    var hexValues: (light: UInt32, dark: UInt32) {
        switch self {
        case .ink: (0x1F1F1F, 0xE8E8E8)
        case .ink2: (0x3D3D41, 0xB4B4B9)
        case .ink3: (0x6B6B70, 0x8E8E93)
        case .background: (0xFFFFFF, 0x1F1F1F)
        case .selection: (0xE8E8E8, 0x38373C)
        }
    }

    /// A colour that switches with the view's light or dark appearance.
    public var color: NSColor {
        NSColor(light: hexValues.light, dark: hexValues.dark)
    }
}

extension NSColor {
    /// A colour that switches with the light or dark appearance it is drawn in.
    convenience init(light: UInt32, dark: UInt32) {
        self.init(name: nil) { appearance in
            let isDark = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
            return NSColor(hex: isDark ? dark : light)
        }
    }

    /// An sRGB colour from 0xRRGGBB.
    convenience init(hex: UInt32, alpha: CGFloat = 1) {
        self.init(
            srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: alpha
        )
    }
}
