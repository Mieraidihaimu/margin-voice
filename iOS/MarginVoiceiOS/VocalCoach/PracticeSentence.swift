import Foundation

struct PracticeSentence: Sendable {
    struct TimedWord: Sendable {
        let text: String
        let start: Double?
        let end: Double?
    }

    struct Word: Sendable {
        let text: String
        let range: Range<String.Index>

        var key: String {
            text.replacingOccurrences(of: "’", with: "'").lowercased()
        }
    }

    let text: String
    let words: [Word]

    private static let wordPattern = try! NSRegularExpression(
        pattern: #"[\p{L}\p{M}\p{N}]+(?:['’][\p{L}\p{M}]+)*"#
    )

    init(_ text: String) {
        self.text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        words = Self.words(in: self.text)
    }

    private static func words(in sentence: String) -> [Word] {
        wordPattern.matches(in: sentence, range: NSRange(sentence.startIndex..., in: sentence))
            .compactMap { match in
                guard let range = Range(match.range, in: sentence) else { return nil }
                return Word(text: String(sentence[range]), range: range)
            }
    }

    // A take can still be replayed and compared acoustically without a transcript.
    func canCompare(_ transcript: String?) -> Bool {
        guard let transcript else { return true }
        let heard = Self.words(in: transcript)
        // For a single spoken word, use the acoustics even if Whisper heard a different spelling or vowel.
        if words.count == 1 { return heard.count == 1 }
        return words.map(\.key) == heard.map(\.key)
    }

    func matchTimings(_ timedWords: [TimedWord], duration: Double) -> [Int: Range<Double>] {
        guard duration.isFinite, duration > 0 else { return [:] }

        let expected = words.map(\.key)
        let heard = timedWords.flatMap { timing in
            let words = Self.words(in: timing.text)
            let range: Range<Double>?
            if words.count == 1, let start = timing.start, let end = timing.end,
               start.isFinite, end.isFinite, start >= 0, start < min(end, duration) {
                range = start..<min(end, duration)
            } else {
                range = nil
            }
            return words.map { (key: $0.key, range: range) }
        }

        let n = expected.count
        let m = heard.count
        guard n > 0, m > 0 else { return [:] }
        let empty = Array(repeating: Array(repeating: 0, count: m + 1), count: n + 1)
        var prefix = empty
        var suffix = empty
        for i in 0..<n {
            for j in 0..<m {
                prefix[i + 1][j + 1] = expected[i] == heard[j].key
                    ? prefix[i][j] + 1 : max(prefix[i][j + 1], prefix[i + 1][j])
            }
        }
        for i in (0..<n).reversed() {
            for j in (0..<m).reversed() {
                suffix[i][j] = expected[i] == heard[j].key
                    ? suffix[i + 1][j + 1] + 1 : max(suffix[i][j + 1], suffix[i + 1][j])
            }
        }

        // Transfer timings only when every optimal alignment agrees on the occurrence.
        let matches = prefix[n][m]
        var results: [Int: Range<Double>] = [:]
        for i in 0..<n {
            guard !(0...m).contains(where: { prefix[i][$0] + suffix[i + 1][$0] == matches }) else { continue }
            let candidates = (0..<m).filter {
                expected[i] == heard[$0].key && prefix[i][$0] + 1 + suffix[i + 1][$0 + 1] == matches
            }
            if candidates.count == 1, let range = heard[candidates[0]].range {
                results[i] = range
            }
        }
        return results
    }
}
