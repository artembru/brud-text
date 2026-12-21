import AppKit
import CoreText

/// What the minimap renders from: the text, its lines and its colours.
@MainActor
struct MinimapSource {
    let text: NSString
    let lineIndex: LineIndex
    let colors: (NSRange) -> [(range: NSRange, color: NSColor)]
    let textColor: NSColor
    let width: CGFloat
    let scale: CGFloat
    /// Theme colours are dynamic; they resolve in the minimap's appearance.
    let appearance: NSAppearance
}

/// Renders minimap chunks without holding up a frame. The syntax trees live
/// on the main thread, so colours are gathered there in small slices, one
/// per run-loop turn; the text is then drawn into a bitmap on a background
/// queue. Only the chunks used most recently are kept.
@MainActor
final class MinimapChunks {
    /// Called on the main thread when a chunk is ready to draw.
    var onChunkReady: () -> Void = {}
    /// How many chunks have been rendered, for tests of the cache.
    private(set) var renderedCount = 0

    private var images: [Int: NSImage] = [:]
    private var lastUse: [Int: Int] = [:]
    private var useClock = 0
    private var requested: [Int] = []
    private var job: ChunkJob?
    private var stepScheduled = false
    /// Bumped whenever the text, theme or width changes; work for an older
    /// generation is dropped when it finishes.
    private var generation = 0
    private var source: (() -> MinimapSource?) = { nil }

    func setSource(_ source: @escaping () -> MinimapSource?) {
        self.source = source
    }

    func image(for chunk: Int) -> NSImage? {
        guard let image = images[chunk] else { return nil }
        useClock += 1
        lastUse[chunk] = useClock
        return image
    }

    func request(_ chunk: Int) {
        guard images[chunk] == nil, job?.chunk != chunk, !requested.contains(chunk) else { return }
        requested.append(chunk)
        scheduleStep()
    }

    func removeAll() {
        generation += 1
        images.removeAll()
        lastUse.removeAll()
        requested.removeAll()
        job = nil
    }

    /// Finishes every requested chunk now (tests).
    func renderAllNow() {
        while job != nil || !requested.isEmpty {
            step(drawSynchronously: true)
        }
    }

    private func scheduleStep() {
        guard !stepScheduled else { return }
        stepScheduled = true
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            stepScheduled = false
            step(drawSynchronously: false)
            if job != nil || !requested.isEmpty { scheduleStep() }
        }
    }

    /// Gathers the colours of one slice of the current chunk, or hands a
    /// finished chunk over for drawing.
    private func step(drawSynchronously: Bool) {
        if job == nil {
            guard !requested.isEmpty, let source = source() else {
                requested.removeAll()
                return
            }
            job = ChunkJob(chunk: requested.removeFirst(), source: source, generation: generation)
        }
        guard var current = job else { return }
        if current.gatherNextSlice() {
            job = current
            return
        }
        job = nil
        renderedCount += 1
        let drawing = current.drawing()
        if drawSynchronously {
            store(drawing.render(), chunk: current.chunk, generation: current.generation, size: drawing.size)
            return
        }
        let chunk = current.chunk, generation = current.generation, size = drawing.size
        DispatchQueue.global(qos: .userInitiated).async {
            let image = drawing.render()
            DispatchQueue.main.async { [weak self] in
                self?.store(image, chunk: chunk, generation: generation, size: size)
            }
        }
    }

    private func store(_ image: CGImage?, chunk: Int, generation: Int, size: NSSize) {
        guard generation == self.generation, let image else { return }
        images[chunk] = NSImage(cgImage: image, size: size)
        useClock += 1
        lastUse[chunk] = useClock
        while images.count > MinimapMetrics.keptChunks,
              let oldest = lastUse.min(by: { $0.value < $1.value })?.key
        {
            images[oldest] = nil
            lastUse[oldest] = nil
        }
        onChunkReady()
    }
}

/// One chunk being prepared: its lines, and the colours gathered so far.
@MainActor
private struct ChunkJob {
    let chunk: Int
    let source: MinimapSource
    let generation: Int
    private let firstLine: Int
    private let lastLine: Int
    private var nextLine: Int
    private var colors: [(range: NSRange, color: NSColor)] = []

    init(chunk: Int, source: MinimapSource, generation: Int) {
        self.chunk = chunk
        self.source = source
        self.generation = generation
        firstLine = chunk * MinimapMetrics.chunkLines
        lastLine = min(source.lineIndex.lineCount, firstLine + MinimapMetrics.chunkLines)
        nextLine = firstLine
    }

    /// Returns false once every slice is done.
    mutating func gatherNextSlice() -> Bool {
        guard nextLine < lastLine else { return false }
        let sliceEnd = min(lastLine, nextLine + MinimapMetrics.sliceLines)
        colors += source.colors(NSRange(
            location: offset(ofLine: nextLine),
            length: offset(ofLine: sliceEnd) - offset(ofLine: nextLine)
        ))
        nextLine = sliceEnd
        return true
    }

    private func offset(ofLine line: Int) -> Int {
        line < source.lineIndex.lineCount ? source.lineIndex.lineStarts[line] : source.text.length
    }

    /// The chunk's lines as attributed strings, ready to draw anywhere.
    func drawing() -> ChunkDrawing {
        var lines: [NSAttributedString] = []
        source.appearance.performAsCurrentDrawingAppearance { lines = attributedLines() }
        return ChunkDrawing(
            lines: lines,
            size: NSSize(
                width: max(1, source.width),
                height: CGFloat(MinimapMetrics.chunkLines) * MinimapMetrics.lineHeight
            ),
            scale: source.scale
        )
    }

    private func attributedLines() -> [NSAttributedString] {
        let font = NSFont.monospacedSystemFont(ofSize: MinimapMetrics.fontSize, weight: .semibold)
        let sorted = colors.sorted { $0.range.location < $1.range.location }
        var lines: [NSAttributedString] = []
        var cursor = 0
        for line in firstLine ..< max(firstLine, lastLine) {
            let lineStart = offset(ofLine: line)
            let length = min(offset(ofLine: line + 1) - lineStart, MinimapMetrics.maxColumns)
            let lineRange = NSRange(location: lineStart, length: length)
            let raw = source.text.substring(with: lineRange)
            let rendered = NSMutableAttributedString(
                string: raw.replacingOccurrences(of: "\t", with: "    "),
                attributes: [.font: font, .foregroundColor: source.textColor.cgColor]
            )
            while cursor < sorted.count, NSMaxRange(sorted[cursor].range) <= lineStart { cursor += 1 }
            // Tabs widen the string, so colours apply only to tab-free lines.
            if rendered.length == length {
                var index = cursor
                while index < sorted.count, sorted[index].range.location < NSMaxRange(lineRange) {
                    let overlap = NSIntersectionRange(sorted[index].range, lineRange)
                    if overlap.length > 0 {
                        rendered.addAttribute(
                            .foregroundColor,
                            value: sorted[index].color.cgColor,
                            range: NSRange(location: overlap.location - lineStart, length: overlap.length)
                        )
                    }
                    index += 1
                }
            }
            lines.append(rendered)
        }
        return lines
    }
}

/// A chunk's text, drawn with Core Text into a bitmap off the main thread.
/// The strings are immutable once built, so handing them over is safe.
private struct ChunkDrawing: @unchecked Sendable {
    let lines: [NSAttributedString]
    let size: NSSize
    let scale: CGFloat

    func render() -> CGImage? {
        let pixelWidth = Int((size.width * scale).rounded(.up))
        let pixelHeight = Int((size.height * scale).rounded(.up))
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let context = CGContext(
                  data: nil,
                  width: pixelWidth,
                  height: pixelHeight,
                  bitsPerComponent: 8,
                  bytesPerRow: 0,
                  space: space,
                  bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue
              )
        else { return nil }
        context.scaleBy(x: scale, y: scale)
        for (row, line) in lines.enumerated() {
            // Core Text draws upwards from a baseline; rows count down from the top.
            let baseline = size.height - CGFloat(row + 1) * MinimapMetrics.lineHeight + MinimapMetrics.descent
            context.textPosition = CGPoint(x: MinimapMetrics.inset, y: baseline)
            CTLineDraw(CTLineCreateWithAttributedString(line), context)
        }
        return context.makeImage()
    }
}
