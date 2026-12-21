// Draws the app icon from docs/brand/logo-b-transparent.png: the B mark with
// "TEXT" in wide-spaced capitals under it, on a dark plate, following
// docs/brand/README.md.
// Usage: swift scripts/make-app-icon.swift  (run from the repository root)
import AppKit

let logoPath = "docs/brand/logo-b-transparent.png"
let iconSet = "App/Resources/Assets.xcassets/AppIcon.appiconset"
let plate = NSColor(srgbRed: 0x1F / 255, green: 0x1F / 255, blue: 0x1F / 255, alpha: 1) // brand ink
let markColor = NSColor.white
let wordColor = NSColor(srgbRed: 0x9A / 255, green: 0x9A / 255, blue: 0xA0 / 255, alpha: 1)
let wordFontName = "Quicksand-Regular"
/// Kept in the repository (SIL Open Font License, see Quicksand-OFL.txt), so
/// the icon never depends on the system font, whose license covers interface
/// text, not artwork.
let wordFontFile = URL(fileURLWithPath: "docs/brand/fonts/Quicksand-Regular.ttf")
/// The slab stem carries more weight than the round bowls, so the B is moved right
/// of the geometric centre to look centred.
let opticalShift: CGFloat = 16

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data((message + "\n").utf8))
    exit(1)
}

guard let logo = NSImage(contentsOfFile: logoPath),
      let logoCG = logo.cgImage(forProposedRect: nil, context: nil, hints: nil)
else { fail("Cannot read \(logoPath)") }

/// Bounding box of the non-transparent pixels, so the mark is placed by its ink.
func opaqueBounds(of image: CGImage) -> CGRect {
    let width = image.width, height = image.height
    var pixels = [UInt8](repeating: 0, count: width * height * 4)
    guard let context = CGContext(
        data: &pixels, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
        space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else { fail("Cannot scan the logo") }
    context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
    var minX = width, minY = height, maxX = 0, maxY = 0
    for y in 0 ..< height {
        for x in 0 ..< width where pixels[(y * width + x) * 4 + 3] > 8 {
            minX = min(minX, x); maxX = max(maxX, x); minY = min(minY, y); maxY = max(maxY, y)
        }
    }
    // Bitmap rows run top-down; CGImage cropping expects the same.
    return CGRect(x: minX, y: height - 1 - maxY, width: maxX - minX + 1, height: maxY - minY + 1)
}

guard let mark = logoCG.cropping(to: opaqueBounds(of: logoCG)) else { fail("Cannot crop the logo") }

// Registered for this process only; nothing is installed on the Mac.
CTFontManagerRegisterFontsForURL(wordFontFile as CFURL, .process, nil)

func wordFont(size: CGFloat) -> NSFont {
    guard let font = NSFont(name: wordFontName, size: size) else { fail("Cannot load \(wordFontFile.path)") }
    return font
}

/// Renders the icon on the 1024-point macOS grid at the given pixel size.
func renderIcon(pixels: Int) -> Data {
    guard let bitmap = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels, bitsPerSample: 8,
        samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
        bytesPerRow: 0, bitsPerPixel: 0
    ) else { fail("Cannot make a bitmap") }
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
    let scale = CGFloat(pixels) / 1024
    NSGraphicsContext.current?.cgContext.scaleBy(x: scale, y: scale)

    let body = NSRect(x: 100, y: 100, width: 824, height: 824)
    plate.setFill()
    NSBezierPath(roundedRect: body, xRadius: 185, yRadius: 185).fill()

    let markWidth: CGFloat = 470
    let markHeight = markWidth * CGFloat(mark.height) / CGFloat(mark.width)
    let markRect = NSRect(x: 512 - markWidth / 2 + opticalShift, y: 430, width: markWidth, height: markHeight)
    if let context = NSGraphicsContext.current?.cgContext {
        // Paint the black mark white: draw it, then fill its shape with the mark colour.
        context.saveGState()
        context.beginTransparencyLayer(auxiliaryInfo: nil)
        context.draw(mark, in: markRect)
        context.setBlendMode(.sourceIn)
        context.setFillColor(markColor.cgColor)
        context.fill(markRect)
        context.endTransparencyLayer()
        context.restoreGState()
    }

    // Capitals tracked out so the word spans exactly the width of the B.
    let font = wordFont(size: 78)
    let plainWidth = NSAttributedString(string: "TEXT", attributes: [.font: font]).size().width
    let kern = (markWidth - plainWidth) / 3
    let word = NSAttributedString(string: "TEXT", attributes: [
        .font: font, .foregroundColor: wordColor, .kern: kern,
    ])
    let wordWidth = word.size().width - kern // no tracking after the last letter
    word.draw(at: NSPoint(x: markRect.midX - wordWidth / 2, y: 270))

    NSGraphicsContext.restoreGraphicsState()
    guard let png = bitmap.representation(using: .png, properties: [:]) else { fail("Cannot encode PNG") }
    return png
}

let sizes: [(points: Int, scale: Int)] = [(16, 1), (16, 2), (32, 1), (32, 2), (128, 1), (128, 2),
                                          (256, 1), (256, 2), (512, 1), (512, 2)]
try? FileManager.default.createDirectory(atPath: iconSet, withIntermediateDirectories: true)
var images: [[String: String]] = []
for size in sizes {
    let name = "icon_\(size.points)x\(size.points)\(size.scale == 2 ? "@2x" : "").png"
    do {
        try renderIcon(pixels: size.points * size.scale).write(to: URL(fileURLWithPath: "\(iconSet)/\(name)"))
    } catch { fail("Cannot write \(name): \(error)") }
    images.append(["idiom": "mac", "size": "\(size.points)x\(size.points)", "scale": "\(size.scale)x",
                   "filename": name])
}

let contents: [String: Any] = ["images": images, "info": ["author": "xcode", "version": 1]]
guard let json = try? JSONSerialization.data(withJSONObject: contents, options: [.prettyPrinted, .sortedKeys])
else { fail("Cannot encode Contents.json") }
FileManager.default.createFile(atPath: "\(iconSet)/Contents.json", contents: json)
FileManager.default.createFile(
    atPath: "App/Resources/Assets.xcassets/Contents.json",
    contents: Data(#"{"info":{"author":"xcode","version":1}}"#.utf8)
)
print("Wrote \(iconSet)")
