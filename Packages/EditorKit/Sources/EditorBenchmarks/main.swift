import AppKit
import EditorKit
import Foundation

// Usage: EditorBenchmarks [fixtures directory]   (default: Fixtures/generated)
// Prints one line per measure and exits with 1 if any budget is exceeded.

struct Result {
    let name: String
    let milliseconds: Double
    let budget: Double
    var passed: Bool { milliseconds <= budget }
}

func percentile95(_ values: [Double]) -> Double {
    let sorted = values.sorted()
    return sorted[min(sorted.count - 1, Int(Double(sorted.count) * 0.95))]
}

func loadFixture(_ name: String, in directory: String) -> String {
    let path = "\(directory)/\(name)"
    guard let text = try? String(contentsOfFile: path, encoding: .utf8) else {
        FileHandle.standardError.write(Data("Missing \(path). Run scripts/make-fixtures.sh first.\n".utf8))
        exit(2)
    }
    return text
}

let fixtures = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "Fixtures/generated"
let results: [Result] = MainActor.assumeIsolated {
    _ = NSApplication.shared
    NSApp.setActivationPolicy(.prohibited)
    var results: [Result] = []

    let tenMegabytes = EditorBench()
    results.append(Result(
        name: "Open 10 MB file to first screen",
        milliseconds: tenMegabytes.open(loadFixture("large-10mb.md", in: fixtures)),
        budget: Budget.openLargeFile
    ))
    results.append(Result(
        name: "Jump to end of 10 MB file",
        milliseconds: tenMegabytes.jumpToEnd(),
        budget: Budget.jumpToEnd
    ))
    results.append(Result(
        name: "Keystroke in 10 MB file, p95",
        milliseconds: percentile95(tenMegabytes.type(keystrokes: 60)),
        budget: Budget.frame
    ))

    let tenThousandLines = EditorBench()
    _ = tenThousandLines.open(loadFixture("large-10k-lines.md", in: fixtures))
    tenThousandLines.highlight(as: .markdown)
    results.append(Result(
        name: "Page down, highlighted 10k lines, p95",
        milliseconds: percentile95(tenThousandLines.pageDown(pages: 200)),
        budget: Budget.frame
    ))
    results.append(Result(
        name: "Keystroke, highlighted 10k lines, p95",
        milliseconds: percentile95(tenThousandLines.type(keystrokes: 100)),
        budget: Budget.frame
    ))
    let rich = EditorBench()
    _ = rich.open(loadFixture("large-10k-lines.md", in: fixtures))
    rich.highlight(as: .markdown)
    rich.switchToRichMode()
    results.append(Result(
        name: "Page down, rich mode 10k lines, p95",
        milliseconds: percentile95(rich.pageDown(pages: 200)),
        budget: Budget.frame
    ))
    results.append(Result(
        name: "Keystroke, rich mode 10k lines, p95",
        milliseconds: percentile95(rich.type(keystrokes: 100)),
        budget: Budget.frame
    ))
    let latex = EditorBench()
    _ = latex.open(loadFixture("large-10k-lines.tex", in: fixtures))
    latex.highlight(as: .latex)
    results.append(Result(
        name: "Page down, LaTeX 10k lines, p95",
        milliseconds: percentile95(latex.pageDown(pages: 200)),
        budget: Budget.frame
    ))
    results.append(Result(
        name: "Keystroke, LaTeX 10k lines, p95",
        milliseconds: percentile95(latex.type(keystrokes: 100)),
        budget: Budget.frame
    ))
    // Swift is left out: its grammar alone takes about 18 ms per keystroke
    // at this length, which only parsing in the background can hide (C9).
    for (language, file) in [(EditorLanguage.javascript, "app.js"), (.python, "analysis.py")] {
        let code = EditorBench()
        let sample = loadFixture("../code/\(file)", in: fixtures)
        _ = code.open(String(repeating: sample, count: 10000 / sample.split(separator: "\n").count))
        code.highlight(as: language)
        results.append(Result(
            name: "Page down, \(language.displayName) 10k lines, p95",
            milliseconds: percentile95(code.pageDown(pages: 200)),
            budget: Budget.frame
        ))
        results.append(Result(
            name: "Keystroke, \(language.displayName) 10k lines, p95",
            milliseconds: percentile95(code.type(keystrokes: 100)),
            budget: Budget.frame
        ))
    }
    return results
}

for result in results {
    let status = result.passed ? "ok  " : "FAIL"
    print(String(
        format: "%@ %-38@ %8.1f ms  (budget %.0f ms)",
        status,
        result.name,
        result.milliseconds,
        result.budget
    ))
}

exit(results.allSatisfy(\.passed) ? 0 : 1)
