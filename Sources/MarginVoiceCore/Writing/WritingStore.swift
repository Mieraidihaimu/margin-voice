import Foundation
import GRDB

public enum WritingStoreError: Error, LocalizedError {
    case unknownBite(String)
    case attemptNotFound(String)

    public var errorDescription: String? {
        switch self {
        case .unknownBite(let id):
            return "Unknown writing framework: \(id)"
        case .attemptNotFound(let id):
            return "Writing practice attempt not found: \(id)"
        }
    }
}

public final class WritingStore: Sendable {
    private let dbQueue: DatabaseQueue

    public init(databaseManager: DatabaseManager) {
        self.dbQueue = databaseManager.dbQueue
    }

    /// Saves an attempt and atomically updates `writing_mastery` in a single write transaction.
    @discardableResult
    public func saveAttempt(
        bite: WritingBite,
        drill: WritingDrill,
        inputMode: WritingInputMode,
        transcript: String,
        audioFilename: String? = nil,
        durationSeconds: Double,
        rubricResults: [String: Bool],
        confidence: WritingConfidence,
        reflectionNote: String? = nil,
        createdAt: Date = Date()
    ) throws -> (attempt: WritingAttempt, mastery: WritingMastery) {
        let score = WritingScheduler.rubricScore(results: rubricResults, criteria: bite.rubricCriteria)
        let encodedResults = WritingAttempt.encodeRubricResults(rubricResults)
        let cleanedNote = reflectionNote?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let finalNote = (cleanedNote?.isEmpty == false) ? cleanedNote : nil

        let attempt = WritingAttempt(
            biteId: bite.id,
            drillId: drill.id,
            inputMode: inputMode,
            transcript: transcript.trimmingCharacters(in: .whitespacesAndNewlines),
            audioFilename: audioFilename,
            durationSeconds: max(0, durationSeconds),
            rubricResultsJson: encodedResults,
            rubricScore: score,
            confidence: confidence,
            reflectionNote: finalNote,
            createdAt: createdAt
        )

        let updatedMastery: WritingMastery = try dbQueue.write { db in
            try attempt.insert(db)

            let existing = try WritingMastery.fetchOne(db, key: bite.id)
            let currentBox = existing?.leitnerBox ?? 0
            let schedule = WritingScheduler.nextReview(
                currentBox: currentBox,
                confidence: confidence,
                from: createdAt
            )

            var mastery = existing ?? WritingMastery(biteId: bite.id)
            mastery.attemptsCount += 1
            mastery.leitnerBox = schedule.box
            mastery.lastRubricScore = score
            mastery.lastPracticedAt = createdAt
            mastery.nextReviewAt = schedule.nextReviewAt
            try mastery.save(db)
            return mastery
        }

        return (attempt, updatedMastery)
    }

    public func fetchMasteryByBiteId() throws -> [String: WritingMastery] {
        try dbQueue.read { db in
            let rows = try WritingMastery.fetchAll(db)
            return Dictionary(uniqueKeysWithValues: rows.map { ($0.biteId, $0) })
        }
    }

    public func fetchAttempts(biteId: String? = nil, limit: Int? = nil) throws -> [WritingAttempt] {
        try dbQueue.read { db in
            var query = WritingAttempt.order(Column("created_at").desc)
            if let biteId {
                query = query.filter(Column("bite_id") == biteId)
            }
            if let limit {
                query = query.limit(limit)
            }
            return try query.fetchAll(db)
        }
    }

    public func updateAttemptTranscript(attemptId: String, transcript: String) throws -> WritingAttempt {
        try dbQueue.write { db in
            guard var attempt = try WritingAttempt.fetchOne(db, key: attemptId) else {
                throw WritingStoreError.attemptNotFound(attemptId)
            }
            attempt.transcript = transcript.trimmingCharacters(in: .whitespacesAndNewlines)
            try attempt.update(db)
            return attempt
        }
    }

    public func deleteAttempt(id: String) throws {
        try dbQueue.write { db in
            _ = try WritingAttempt.deleteOne(db, key: id)
        }
    }

    public func fetchUpNextQueue(
        catalog: [WritingBite] = WritingCatalog.all,
        now: Date = Date()
    ) throws -> [WritingUpNextItem] {
        let (masteryByBiteId, lastDrillIdByBiteId) = try dbQueue.read { db -> ([String: WritingMastery], [String: String]) in
            let masteryRows = try WritingMastery.fetchAll(db)
            let masteryMap = Dictionary(uniqueKeysWithValues: masteryRows.map { ($0.biteId, $0) })

            let attempts = try WritingAttempt
                .order(Column("created_at").desc)
                .fetchAll(db)
            var lastDrillMap: [String: String] = [:]
            for attempt in attempts where lastDrillMap[attempt.biteId] == nil {
                lastDrillMap[attempt.biteId] = attempt.drillId
            }
            return (masteryMap, lastDrillMap)
        }

        return WritingScheduler.prioritizedQueue(
            catalog: catalog,
            masteryByBiteId: masteryByBiteId,
            lastDrillIdByBiteId: lastDrillIdByBiteId,
            now: now
        )
    }

    public func fetchOverview(
        catalog: [WritingBite] = WritingCatalog.all,
        recentLimit: Int = 20,
        trendLimit: Int = 24,
        now: Date = Date()
    ) throws -> WritingPracticeOverview {
        let queue = try fetchUpNextQueue(catalog: catalog, now: now)
        let masteryByBiteId = try fetchMasteryByBiteId()
        let allAttempts = try fetchAttempts()

        let sharpCount = masteryByBiteId.values.filter(\.isSharp).count
        let dueCount = masteryByBiteId.values.filter { $0.isDue(at: now) }.count

        let avgScore: Double
        if allAttempts.isEmpty {
            avgScore = 0
        } else {
            avgScore = allAttempts.map(\.rubricScore).reduce(0, +) / Double(allAttempts.count)
        }

        let recentAttempts = Array(allAttempts.prefix(recentLimit))
        let chronologicalForTrend = Array(allAttempts.prefix(trendLimit).reversed())
        let trendPoints = chronologicalForTrend.enumerated().map { idx, attempt in
            let title = WritingCatalog.bite(withId: attempt.biteId)?.title ?? attempt.biteId
            return WritingTrendPoint(
                id: attempt.id,
                index: idx + 1,
                biteTitle: title,
                rubricScore: attempt.rubricScore,
                createdAt: attempt.createdAt
            )
        }

        return WritingPracticeOverview(
            totalBites: catalog.count,
            sharpCount: sharpCount,
            dueCount: dueCount,
            totalAttempts: allAttempts.count,
            averageRubricScore: avgScore,
            upNext: queue.first,
            masteryByBiteId: masteryByBiteId,
            recentAttempts: recentAttempts,
            trendPoints: trendPoints
        )
    }

    /// Prunes old audio files in `directory` keeping at most `keepLatestCount` audio filenames referenced by recent attempts.
    public func prunePracticeAudioFiles(in directory: URL, keepLatestCount: Int = 10) throws {
        let attemptsWithAudio = try dbQueue.read { db in
            try WritingAttempt
                .filter(Column("audio_filename") != nil)
                .order(Column("created_at").desc)
                .fetchAll(db)
        }

        let keepSet = Set(attemptsWithAudio.prefix(max(0, keepLatestCount)).compactMap(\.audioFilename))
        let dropAttempts = attemptsWithAudio.dropFirst(max(0, keepLatestCount))
        for attempt in dropAttempts {
            if let filename = attempt.audioFilename {
                let fileURL = directory.appendingPathComponent(filename)
                try? FileManager.default.removeItem(at: fileURL)
            }
        }

        if let contents = try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil) {
            for url in contents where !keepSet.contains(url.lastPathComponent) {
                try? FileManager.default.removeItem(at: url)
            }
        }
    }
}
