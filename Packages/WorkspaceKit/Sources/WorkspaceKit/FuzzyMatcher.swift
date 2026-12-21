/// Ranks paths against what was typed in quick open. Every typed character
/// must appear in order; matches in the file name, at the start of a word and
/// in runs score higher, and shorter paths win ties.
public enum FuzzyMatcher {
    public static func score(_ query: String, in path: String) -> Int? {
        let query = Array(query.lowercased().filter { !$0.isWhitespace })
        guard !query.isEmpty else { return 0 }
        let characters = Array(path.lowercased())
        let fileNameStart = (characters.lastIndex(of: "/") ?? -1) + 1
        var score = 0, queryIndex = 0, previousMatch = -2
        for (index, character) in characters.enumerated() where queryIndex < query.count {
            guard character == query[queryIndex] else { continue }
            score += 1
            if index == previousMatch + 1 { score += Weight.run }
            if index >= fileNameStart { score += Weight.fileName }
            if index == 0 || "/-_. ".contains(characters[index - 1]) { score += Weight.wordStart }
            previousMatch = index
            queryIndex += 1
        }
        guard queryIndex == query.count else { return nil }
        return score * Weight.scale - characters.count
    }

    /// The best `limit` paths for `query`, best first.
    public static func best(_ query: String, in paths: [String], limit: Int) -> [String] {
        paths.compactMap { path in score(query, in: path).map { (path, $0) } }
            .sorted { $0.1 != $1.1 ? $0.1 > $1.1 : $0.0 < $1.0 }
            .prefix(limit)
            .map(\.0)
    }

    private enum Weight {
        static let run = 3
        static let fileName = 2
        static let wordStart = 4
        /// Keeps match quality ahead of path length.
        static let scale = 100
    }
}
