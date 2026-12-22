// Draws the background of the installer window: an arrow from the app to
// Applications and two lines of text. It is light because Finder writes icon
// labels in black over a picture, in dark mode too.
// Usage: swift scripts/installer/draw-background.swift <output.png> <scale>
// (run from the repository root; the positions match write-layout.swift)
import AppKit

let size = NSSize(width: 640, height: 400)
let iconCentres = [NSPoint(x: 170, y: 160), NSPoint(x: 470, y: 160)] // from the top left
let ink = NSColor(srgbRed: 0x1F / 255, green: 0x1F / 255, blue: 0x1F / 255, alpha: 1) // brand ink
let paperTop = NSColor(srgbRed: 0xFA / 255, green: 0xFA / 255, blue: 0xFB / 255, alpha: 1)
let paperBottom = NSColor(srgbRed: 0xE8 / 255, green: 0xE8 / 255, blue: 0xEB / 255, alpha: 1)
/// The Finder preview starts only once the app has been opened.
let message = "Drag Brud Text to Applications,\nthen open it once"
let fontFile = URL(fileURLWithPath: "docs/brand/fonts/Quicksand-Regular.ttf")

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data((message + "\n").utf8))
    exit(1)
}

guard CommandLine.arguments.count == 3, let scale = Int(CommandLine.arguments[2]) else {
    fail("Usage: draw-background.swift <output.png> <scale>")
}

CTFontManagerRegisterFontsForURL(fontFile as CFURL, .process, nil)
guard let font = NSFont(name: "Quicksand-Regular", size: 20) else { fail("Cannot load \(fontFile.path)") }
guard let bitmap = NSBitmapImageRep(
    bitmapDataPlanes: nil, pixelsWide: Int(size.width) * scale, pixelsHigh: Int(size.height) * scale,
    bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
    bytesPerRow: 0, bitsPerPixel: 0
) else { fail("Cannot make a bitmap") }
bitmap.size = size // so the 2x image is read as Retina, not as larger

/// AppKit draws from the bottom left; Finder places icons from the top left.
func flipped(_ y: CGFloat) -> CGFloat { size.height - y }

NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
NSGradient(starting: paperTop, ending: paperBottom)?.draw(in: NSRect(origin: .zero, size: size), angle: -90)

let arrow = NSBezierPath()
let arrowY = flipped(iconCentres[0].y), tip = size.width / 2 + 32
arrow.move(to: NSPoint(x: size.width / 2 - 32, y: arrowY))
arrow.line(to: NSPoint(x: tip, y: arrowY))
arrow.move(to: NSPoint(x: tip - 13, y: arrowY + 13))
arrow.line(to: NSPoint(x: tip, y: arrowY))
arrow.line(to: NSPoint(x: tip - 13, y: arrowY - 13))
arrow.lineWidth = 4
arrow.lineCapStyle = .round
arrow.lineJoinStyle = .round
ink.setStroke()
arrow.stroke()

let centred = NSMutableParagraphStyle()
centred.alignment = .center
let text = NSAttributedString(
    string: message, attributes: [.font: font, .foregroundColor: ink, .paragraphStyle: centred]
)
let textHeight = text.size().height
text.draw(in: NSRect(x: 0, y: flipped(312) - textHeight / 2, width: size.width, height: textHeight))

guard let png = bitmap.representation(using: .png, properties: [:]) else { fail("Cannot encode PNG") }
do { try png.write(to: URL(fileURLWithPath: CommandLine.arguments[1])) } catch { fail("\(error)") }
