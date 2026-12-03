import Foundation

public struct WritingReviewSchedule: Equatable, Sendable {
    public let box: Int
    public let intervalDays: Int
    public let nextReviewAt: Date

    public init(box: Int, intervalDays: Int, nextReviewAt: Date) {
        self.box = box
        self.intervalDays = intervalDays
        self.nextReviewAt = nextReviewAt
    }
}

public enum WritingScheduler {
    /// Leitner intervals in days for boxes 0...4.
    public static let leitnerIntervalsDays: [Int] = [1, 3, 7, 14, 30]

    public static func intervalDays(forBox box: Int) -> Int {
        let clamped = min(max(0, box), leitnerIntervalsDays.count - 1)
        return leitnerIntervalsDays[clamped]
    }

    public static func nextBox(currentBox: Int, confidence: WritingConfidence) -> Int {
        let clampedCurrent = min(max(0, currentBox), leitnerIntervalsDays.count - 1)
        switch confidence {
        case .fumbled:
            return 0
        case .gotIt:
            return min(leitnerIntervalsDays.count - 1, clampedCurrent + 1)
        case .automatic:
            return min(leitnerIntervalsDays.count - 1, clampedCurrent + 2)
        }
    }

    public static func nextReview(
        currentBox: Int,
        confidence: WritingConfidence,
        from date: Date = Date(),
        calendar: Calendar = .current
    ) -> WritingReviewSchedule {
        let targetBox = nextBox(currentBox: currentBox, confidence: confidence)
        let days = intervalDays(forBox: targetBox)
        let nextDate = calendar.date(byAdding: .day, value: days, to: date)
            ?? date.addingTimeInterval(TimeInterval(days * 86_400))
        return WritingReviewSchedule(box: targetBox, intervalDays: days, nextReviewAt: nextDate)
    }

    public static func rubricScore(results: [String: Bool], criteria: [RubricItem]) -> Double {
        guard !criteria.isEmpty else { return 0 }
        let passed = criteria.reduce(into: 0) { count, item in
            if results[item.id] == true {
                count += 1
            }
        }
        return Double(passed) / Double(criteria.count)
    }

    public static func wordCount(in text: String) -> Int {
        text.split { $0.isWhitespace || $0.isNewline }.count
    }

    public static func sentenceCount(in text: String) -> Int {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return 0 }

        var count = 0
        trimmed.enumerateSubstrings(in: trimmed.startIndex..<trimmed.endIndex, options: .bySentences) { substring, _, _, _ in
            if let s = substring?.trimmingCharacters(in: .whitespacesAndNewlines), !s.isEmpty {
                count += 1
            }
        }
        return max(count, 1)
    }

    public static func recommendedDrill(
        for bite: WritingBite,
        lastDrillId: String?
    ) -> WritingDrill {
        guard !bite.drills.isEmpty else {
            return WritingDrill(
                id: "\(bite.id)_fallback",
                biteId: bite.id,
                title: bite.title,
                prompt: bite.whenToUse,
                audience: "Your listener",
                targetSeconds: 60
            )
        }
        if let lastDrillId,
           let lastIndex = bite.drills.firstIndex(where: { $0.id == lastDrillId }) {
            let nextIndex = (lastIndex + 1) % bite.drills.count
            return bite.drills[nextIndex]
        }
        return bite.drills[0]
    }

    /// Prioritizes overdue reviews (oldest first), then unstarted frameworks, then upcoming reviews.
    public static func prioritizedQueue(
        catalog: [WritingBite],
        masteryByBiteId: [String: WritingMastery],
        lastDrillIdByBiteId: [String: String] = [:],
        now: Date = Date()
    ) -> [WritingUpNextItem] {
        var dueItems: [(WritingBite, WritingMastery, Date)] = []
        var unstartedItems: [(WritingBite, WritingMastery?)] = []
        var upcomingItems: [(WritingBite, WritingMastery, Date)] = []

        for bite in catalog {
            let mastery = masteryByBiteId[bite.id]
            if let mastery, mastery.attemptsCount > 0 {
                if let nextReview = mastery.nextReviewAt {
                    if nextReview <= now {
                        dueItems.append((bite, mastery, nextReview))
                    } else {
                        upcomingItems.append((bite, mastery, nextReview))
                    }
                } else {
                    dueItems.append((bite, mastery, .distantPast))
                }
            } else {
                unstartedItems.append((bite, mastery))
            }
        }

        dueItems.sort { $0.2 < $1.2 }
        upcomingItems.sort { $0.2 < $1.2 }

        var result: [WritingUpNextItem] = []
        for (bite, mastery, _) in dueItems {
            result.append(WritingUpNextItem(
                bite: bite,
                mastery: mastery,
                reason: .dueReview,
                recommendedDrill: recommendedDrill(for: bite, lastDrillId: lastDrillIdByBiteId[bite.id])
            ))
        }
        for (bite, mastery) in unstartedItems {
            result.append(WritingUpNextItem(
                bite: bite,
                mastery: mastery,
                reason: .unstarted,
                recommendedDrill: recommendedDrill(for: bite, lastDrillId: lastDrillIdByBiteId[bite.id])
            ))
        }
        for (bite, mastery, _) in upcomingItems {
            result.append(WritingUpNextItem(
                bite: bite,
                mastery: mastery,
                reason: .upcomingReview,
                recommendedDrill: recommendedDrill(for: bite, lastDrillId: lastDrillIdByBiteId[bite.id])
            ))
        }
        return result
    }
}
