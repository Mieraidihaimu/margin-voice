import Foundation
import NaturalLanguage

public struct OralRecallEvaluation: Equatable, Sendable {
    public let conceptCoverageScore: Double
    public let rubricScore: Double
    public let blendedScore: Double
    public let matchedConcepts: [String]
    public let missedConcepts: [String]

    public init(
        conceptCoverageScore: Double,
        rubricScore: Double,
        blendedScore: Double,
        matchedConcepts: [String],
        missedConcepts: [String]
    ) {
        self.conceptCoverageScore = conceptCoverageScore
        self.rubricScore = rubricScore
        self.blendedScore = blendedScore
        self.matchedConcepts = matchedConcepts
        self.missedConcepts = missedConcepts
    }
}

public enum ComprehensionScorer {
    public static func clampScore(_ score: Double) -> Double {
        min(1.0, max(0.0, score))
    }

    public static func effectiveWPM(rawWPM: Double, comprehensionScore: Double) -> Double {
        max(0.0, rawWPM) * clampScore(comprehensionScore)
    }

    public static func scoreMCQs(
        questions: [ComprehensionQuestion],
        selectedIndices: [String: Int]
    ) -> (score: Double, correctCount: Int) {
        guard !questions.isEmpty else { return (0.0, 0) }
        var correct = 0
        for q in questions {
            if selectedIndices[q.id] == q.correctIndex {
                correct += 1
            }
        }
        let score = Double(correct) / Double(questions.count)
        return (clampScore(score), correct)
    }

    public static func extractLemmas(from text: String) -> Set<String> {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }

        let tagger = NLTagger(tagSchemes: [.lemma])
        tagger.string = trimmed
        var lemmas: Set<String> = []

        tagger.enumerateTags(
            in: trimmed.startIndex..<trimmed.endIndex,
            unit: .word,
            scheme: .lemma,
            options: [.omitWhitespace, .omitPunctuation, .omitOther]
        ) { lemmaTag, range in
            let raw = String(trimmed[range])
                .lowercased()
                .trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
            if !raw.isEmpty {
                lemmas.insert(raw)
            }
            if let lemma = lemmaTag?.rawValue
                .lowercased()
                .trimmingCharacters(in: CharacterSet.alphanumerics.inverted),
               !lemma.isEmpty {
                lemmas.insert(lemma)
            }
            return true
        }
        return lemmas
    }

    public static func rubricScore(ratings: [SelfAuditCriterion: SelfAuditRating]) -> Double {
        let criteria = SelfAuditCriterion.allCases
        guard !criteria.isEmpty else { return 0.0 }
        let total = criteria.reduce(0.0) { partial, criterion in
            partial + (ratings[criterion]?.rawValue ?? 0.0)
        }
        return clampScore(total / Double(criteria.count))
    }

    public static func evaluateOralRecall(
        transcript: String,
        expectedConcepts: [String],
        selfAuditRatings: [SelfAuditCriterion: SelfAuditRating]
    ) -> OralRecallEvaluation {
        let trimmed = transcript.trimmingCharacters(in: .whitespacesAndNewlines)
        let rubric = rubricScore(ratings: selfAuditRatings)

        guard !trimmed.isEmpty else {
            let blended = expectedConcepts.isEmpty ? rubric : (0.40 * rubric)
            return OralRecallEvaluation(
                conceptCoverageScore: 0.0,
                rubricScore: rubric,
                blendedScore: clampScore(blended),
                matchedConcepts: [],
                missedConcepts: expectedConcepts
            )
        }

        let transcriptLemmas = extractLemmas(from: trimmed)
        var matched: [String] = []
        var missed: [String] = []

        for concept in expectedConcepts {
            let conceptLemmas = extractLemmas(from: concept)
            let directMatch = trimmed.localizedCaseInsensitiveContains(concept)
            let lemmaMatch = !conceptLemmas.isEmpty && conceptLemmas.allSatisfy { transcriptLemmas.contains($0) }
            if directMatch || lemmaMatch {
                matched.append(concept)
            } else {
                missed.append(concept)
            }
        }

        let conceptScore: Double
        if expectedConcepts.isEmpty {
            conceptScore = rubric
        } else {
            conceptScore = clampScore(Double(matched.count) / Double(expectedConcepts.count))
        }

        let blended: Double
        if expectedConcepts.isEmpty {
            blended = rubric
        } else {
            blended = clampScore((0.60 * conceptScore) + (0.40 * rubric))
        }

        return OralRecallEvaluation(
            conceptCoverageScore: conceptScore,
            rubricScore: rubric,
            blendedScore: blended,
            matchedConcepts: matched,
            missedConcepts: missed
        )
    }

    public static func combineBuiltInScores(mcqScore: Double, oralEvaluation: OralRecallEvaluation?) -> Double {
        let clampedMCQ = clampScore(mcqScore)
        guard let oralEvaluation else {
            return clampedMCQ
        }
        return clampScore((0.70 * clampedMCQ) + (0.30 * oralEvaluation.blendedScore))
    }

    public static func applyAdaptiveProgression(
        profile: ReadingProfile,
        rawWPM: Double,
        comprehensionScore: Double,
        now: Date = Date()
    ) -> (updatedProfile: ReadingProfile, adjustment: ReadingAdaptiveAdjustment) {
        var next = profile
        next.updatedAt = now
        let score = clampScore(comprehensionScore)

        if !profile.mode.usesAdaptiveSpeed {
            let calibrated = ReadingPacerMath.clampedWPM(Int(rawWPM.rounded()))
            next.baselineWPM = rawWPM
            next.currentTargetWPM = calibrated
            next.consecutivePassStreak = 0
            return (next, .baselineRecorded(wpm: calibrated))
        }

        if score >= 0.80 {
            next.consecutivePassStreak += 1
            if next.consecutivePassStreak >= 2 {
                let step = score >= 0.90 ? 20 : 15
                let oldWPM = next.currentTargetWPM
                let bumped = ReadingPacerMath.clampedWPM(oldWPM + step)
                next.currentTargetWPM = bumped
                next.consecutivePassStreak = 0
                return (next, .increased(newWPM: bumped, delta: bumped - oldWPM))
            } else {
                return (next, .held(wpm: next.currentTargetWPM, streak: next.consecutivePassStreak))
            }
        } else if score >= 0.60 {
            next.consecutivePassStreak = 0
            return (next, .held(wpm: next.currentTargetWPM, streak: 0))
        } else {
            let oldWPM = next.currentTargetWPM
            let lowered = ReadingPacerMath.clampedWPM(oldWPM - 20)
            next.currentTargetWPM = lowered
            next.consecutivePassStreak = 0
            let suggestSmaller = next.preferredChunkSize > 2
            return (
                next,
                .decreased(
                    newWPM: lowered,
                    delta: lowered - oldWPM,
                    suggestSmallerChunk: suggestSmaller
                )
            )
        }
    }
}
