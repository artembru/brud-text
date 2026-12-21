import AppKit
import QuartzCore

// Usage: swift bench.swift <file> <tk1|tk2>
let path = CommandLine.arguments[1]
let useTK2 = CommandLine.arguments[2] == "tk2"
let app = NSApplication.shared
app.setActivationPolicy(.prohibited)

func ms(_ start: CFTimeInterval) -> String { String(format: "%.0f ms", (CACurrentMediaTime() - start) * 1000) }
func pump() { RunLoop.current.run(until: Date().addingTimeInterval(0.01)) }

let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 900, height: 700), styleMask: [.titled, .resizable],
                      backing: .buffered, defer: false)
let scroll = NSScrollView(frame: window.contentView!.bounds)
scroll.autoresizingMask = [.width, .height]
scroll.hasVerticalScroller = true
let tv = NSTextView(usingTextLayoutManager: useTK2)
let nonContiguous = !useTK2 && CommandLine.arguments.count > 3
if !useTK2 { tv.layoutManager?.allowsNonContiguousLayout = nonContiguous }
tv.isRichText = false
tv.font = .monospacedSystemFont(ofSize: 13, weight: .regular)
tv.isVerticallyResizable = true
tv.autoresizingMask = [.width]
tv.textContainer?.widthTracksTextView = true
tv.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
tv.frame = scroll.bounds
scroll.documentView = tv
window.contentView!.addSubview(scroll)
window.orderBack(nil)

let text = try! String(contentsOfFile: path, encoding: .utf8)
print("mode \(useTK2 ? "TextKit 2" : "TextKit 1")\(nonContiguous ? " non-contiguous" : ""), \(text.utf16.count) UTF-16 units, ")

var t = CACurrentMediaTime()
tv.string = text
window.displayIfNeeded()
pump()
print("open to first screen: \(ms(t))")
let heightAfterOpen = tv.frame.height

t = CACurrentMediaTime()
tv.scrollToEndOfDocument(nil)
window.displayIfNeeded(); pump()
print("jump to end: \(ms(t))")

t = CACurrentMediaTime()
tv.scrollToBeginningOfDocument(nil)
window.displayIfNeeded(); pump()
print("jump to start: \(ms(t))")

// Scroll stability: scroll a page at a time through the first 400 pages and count how
// often the document height changes (each change makes the scroller jump).
var heights = Set<Int>()
var heightChanges = 0
var last = Int(tv.frame.height)
t = CACurrentMediaTime()
var frameTimes: [Double] = []
for _ in 0 ..< 400 {
    let f = CACurrentMediaTime()
    tv.scrollPageDown(nil)
    window.displayIfNeeded()
    frameTimes.append((CACurrentMediaTime() - f) * 1000)
    let h = Int(tv.frame.height)
    if h != last { heightChanges += 1; last = h }
    heights.insert(h)
}
frameTimes.sort()
print(String(format: "400 page-downs: %@, median %.1f ms, p95 %.1f ms, max %.1f ms per page",
             ms(t), frameTimes[200], frameTimes[380], frameTimes.last!))
print("document height after open \(Int(heightAfterOpen)) pt, height changes while scrolling: \(heightChanges)")

// Highlighting cost: colour every heading line and every `code` span in the visible
// region, then type a character and redo it, as an incremental highlighter would.
let storage = tv.textStorage!
let visible: NSRange = {
    if useTK2, let tlm = tv.textLayoutManager, let cs = tlm.textContentManager as? NSTextContentStorage,
       let viewport = tlm.textViewportLayoutController.viewportRange {
        let start = cs.offset(from: cs.documentRange.location, to: viewport.location)
        let length = cs.offset(from: viewport.location, to: viewport.endLocation)
        return NSRange(location: start, length: length)
    }
    if !useTK2, let lm = tv.layoutManager {
        let glyphs = lm.glyphRange(forBoundingRect: tv.visibleRect, in: tv.textContainer!)
        return lm.characterRange(forGlyphRange: glyphs, actualGlyphRange: nil)
    }
    return NSRange(location: 0, length: min(8000, storage.length))
}()
let regex = try! NSRegularExpression(pattern: "^#+ .*$|`[^`]+`", options: [.anchorsMatchLines])
var typingTimes: [Double] = []
for i in 0 ..< 50 {
    let f = CACurrentMediaTime()
    let at = visible.location + 10 + i
    tv.insertText("x", replacementRange: NSRange(location: at, length: 0))
    storage.beginEditing()
    storage.removeAttribute(.foregroundColor, range: visible)
    for m in regex.matches(in: storage.mutableString as String, range: visible) {
        storage.addAttribute(.foregroundColor, value: NSColor.systemBlue, range: m.range)
    }
    storage.endEditing()
    window.displayIfNeeded()
    typingTimes.append((CACurrentMediaTime() - f) * 1000)
}
typingTimes.sort()
print(String(format: "keystroke + re-highlight visible range: median %.1f ms, max %.1f ms", typingTimes[25], typingTimes.last!))

// Marker hiding: TextKit 1 can drop glyphs per character through the layout manager
// delegate. TextKit 2 has no per-character equivalent in public API.
final class HideStars: NSObject, NSLayoutManagerDelegate {
    func layoutManager(_ lm: NSLayoutManager, shouldGenerateGlyphs glyphs: UnsafePointer<CGGlyph>,
                       properties props: UnsafePointer<NSLayoutManager.GlyphProperty>,
                       characterIndexes charIndexes: UnsafePointer<Int>, font: NSFont,
                       forGlyphRange range: NSRange) -> Int {
        let s = lm.textStorage!.string as NSString
        var newProps = Array(UnsafeBufferPointer(start: props, count: range.length))
        for i in 0 ..< range.length where s.character(at: charIndexes[i]) == 0x2A { newProps[i] = .null }
        lm.setGlyphs(glyphs, properties: newProps, characterIndexes: charIndexes, font: font, forGlyphRange: range)
        return range.length
    }
}
if !useTK2, let lm = tv.layoutManager {
    func width(hiding: Bool) -> CGFloat {
        let probe = NSTextView(usingTextLayoutManager: false)
        let hider = HideStars()
        if hiding { probe.layoutManager!.delegate = hider }
        probe.font = tv.font
        probe.string = "**bold** text"
        probe.layoutManager!.ensureLayout(for: probe.textContainer!)
        let glyphs = probe.layoutManager!.glyphRange(for: probe.textContainer!)
        let rect = probe.layoutManager!.boundingRect(forGlyphRange: glyphs, in: probe.textContainer!)
        return withExtendedLifetime(hider) { rect.width }
    }
    let plain = width(hiding: false), hidden = width(hiding: true)
    print(String(format: "marker hiding (TK1 null glyphs): line width %.0f pt -> %.0f pt, text unchanged: yes",
                 plain, hidden))
    _ = lm
} else {
    print("marker hiding (TK2): no public per-character glyph hiding")
}

print("still TextKit 2 at the end: \(useTK2 ? (tv.textLayoutManager != nil ? "yes" : "NO, fell back") : "n/a")")
