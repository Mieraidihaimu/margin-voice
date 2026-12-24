import Foundation

struct Finding: Equatable, Sendable {
    enum Category: String, Sendable {
        case accent = "Accent refinement"
        case naturalness = "Naturalness"
    }

    let index: Int
    let category: Category
    let topic: String
    let observation: String
    let action: String
}

struct PracticeReview: Sendable {
    var findings: [Finding] = []
    var comparedVowel = false
    var transcript: String?
    var transcriptionFailed = false
    var note: String?

    var focusWords: Set<Int> { Set(findings.map(\.index)) }

    static func make(prompt: PracticeSentence, take: CoachSession.Take, reference: CoachSession.Take,
                     canCompare: Bool, transcript: String?) -> Self {
        var review = Self(transcript: transcript)
        let contour = take.contour
        guard !contour.overall.isEmpty else {
            review.note = "Your voice was too quiet to draw a pitch trace. Try another take."
            return review
        }
        let cues = contour.practiceCues(comparedTo: reference.contour)
        guard prompt.words.count == 1 else {
            review.findings = cues.values.sorted { $0.index < $1.index }
            if contour.ranges.isEmpty {
                review.note = "Play the full take to review your recording."
            } else if canCompare {
                review.note = "Tap a word to listen back or practise it on its own."
            } else {
                review.note = "Tap a matched word to compare it with Emma’s."
            }
            return review
        }
        guard canCompare else {
            review.note = "Say just the displayed word to compare your pronunciation."
            return review
        }
        if let vowel = take.vowel, let target = reference.vowel, let focus = BritishVowelGuide.bundled[prompt.words[0].key],
           let comparison = VowelMatch.compare(vowel, with: target) {
            review.comparedVowel = true
            if comparison.match != .close {
                review.findings.append(Finding(index: 0, category: .accent, topic: "/\(focus.symbol)/ vowel",
                                               observation: "Your vowel differs from Emma’s.",
                                               action: "\(comparison.direction) Try matching /\(focus.symbol)/."))
            } else if focus.supportsDuration, let own = vowel.voicedDuration, let other = target.voicedDuration,
                      abs(own - other) > 0.075, max(own, other) > 1.6 * min(own, other) {
                let long = own > other
                review.findings.append(Finding(index: 0, category: .accent, topic: "/\(focus.symbol)/ length",
                                               observation: "Your vowel sounds \(long ? "longer" : "shorter") than Emma’s.",
                                               action: long ? "Release the vowel a little sooner." : "Hold the vowel for another beat."))
            }
        }
        if let cue = cues[0] {
            review.findings.append(cue)
        }
        return review
    }
}

struct PracticeHistory {
    private(set) var counts: [String: Int] = [:]

    mutating func record(_ review: PracticeReview) {
        for topic in Set(review.findings.map(\.topic)) {
            counts[topic, default: 0] += 1
        }
    }

    var recurring: (topic: String, count: Int)? {
        guard let entry = counts.sorted(by: { $0.value == $1.value ? $0.key < $1.key : $0.value > $1.value }).first,
              entry.value > 1 else { return nil }
        return (entry.key, entry.value)
    }
}
