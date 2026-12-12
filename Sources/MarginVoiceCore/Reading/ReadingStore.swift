import Foundation
import GRDB

public final class ReadingStore: Sendable {
    private let dbQueue: DatabaseQueue

    public init(databaseManager: DatabaseManager) {
        self.dbQueue = databaseManager.dbQueue
    }

    @discardableResult
    public func upsertPassage(_ passage: ReadingPassage) throws -> ReadingPassage {
        let record = ReadingPassageRecord(passage: passage)
        try dbQueue.write { db in
            if var existing = try ReadingPassageRecord.fetchOne(db, key: record.id) {
                existing.title = record.title
                existing.source = record.source
                existing.difficulty = record.difficulty
                existing.wordCount = record.wordCount
                existing.bodyMarkdown = record.bodyMarkdown
                existing.expectedConceptsJson = record.expectedConceptsJson
                try existing.update(db)
            } else {
                try record.insert(db)
            }
        }
        return passage
    }

    public func fetchImportedPassages() throws -> [ReadingPassage] {
        try dbQueue.read { db in
            let records = try ReadingPassageRecord
                .filter(Column("source") != PassageSource.builtIn.rawValue)
                .order(Column("created_at").desc)
                .fetchAll(db)
            return records.map { $0.toPassage() }
        }
    }

    public func deletePassage(id: String) throws {
        try dbQueue.write { db in
            _ = try ReadingPassageRecord.deleteOne(db, key: id)
        }
    }

    public func fetchProfile(for mode: ReadingMode) throws -> ReadingProfile {
        try dbQueue.read { db in
            if let existing = try ReadingProfile.fetchOne(db, key: mode.rawValue) {
                return existing
            }
            return ReadingProfile(mode: mode)
        }
    }

    public func fetchAllProfiles() throws -> [ReadingMode: ReadingProfile] {
        try dbQueue.read { db in
            let rows = try ReadingProfile.fetchAll(db)
            var map: [ReadingMode: ReadingProfile] = [:]
            for row in rows {
                map[row.mode] = row
            }
            for mode in ReadingMode.allCases where map[mode] == nil {
                map[mode] = ReadingProfile(mode: mode)
            }
            return map
        }
    }

    @discardableResult
    public func saveProfile(_ profile: ReadingProfile) throws -> ReadingProfile {
        try dbQueue.write { db in
            try profile.save(db)
            return profile
        }
    }

    @discardableResult
    public func saveAttemptAndAdvanceProfile(
        passage: ReadingPassage,
        mode: ReadingMode,
        targetWPM: Int,
        rawWPM: Double,
        comprehensionScore: Double,
        chunkSize: Int,
        readingDurationSec: Double,
        oralTranscript: String? = nil,
        matchedConcepts: [String] = [],
        now: Date = Date()
    ) throws -> (attempt: ReadingAttempt, profile: ReadingProfile, adjustment: ReadingAdaptiveAdjustment) {
        let clampedScore = ComprehensionScorer.clampScore(comprehensionScore)
        let eWPM = ComprehensionScorer.effectiveWPM(rawWPM: rawWPM, comprehensionScore: clampedScore)
        let cleanedTranscript = oralTranscript?.trimmingCharacters(in: .whitespacesAndNewlines)
        let finalTranscript = (cleanedTranscript?.isEmpty == false) ? cleanedTranscript : nil
        let matchedJSON: String? = matchedConcepts.isEmpty ? nil : ReadingPassageRecord.encodeConcepts(matchedConcepts)

        let attempt = ReadingAttempt(
            passageID: passage.id,
            mode: mode,
            targetWPM: targetWPM,
            rawWPM: rawWPM,
            comprehensionScore: clampedScore,
            effectiveWPM: eWPM,
            chunkSize: chunkSize,
            readingDurationSec: max(0.25, readingDurationSec),
            oralTranscript: finalTranscript,
            matchedConceptsJSON: matchedJSON,
            createdAt: now
        )

        return try dbQueue.write { db in
            // Ensure imported passages exist in reading_passage for reference
            if passage.source != .builtIn {
                let record = ReadingPassageRecord(passage: passage)
                if try ReadingPassageRecord.fetchOne(db, key: record.id) == nil {
                    try record.insert(db)
                }
            }

            try attempt.insert(db)

            var profile = try ReadingProfile.fetchOne(db, key: mode.rawValue) ?? ReadingProfile(mode: mode)
            profile.preferredChunkSize = max(1, min(4, chunkSize))

            let (updatedProfile, adjustment) = ComprehensionScorer.applyAdaptiveProgression(
                profile: profile,
                rawWPM: rawWPM,
                comprehensionScore: clampedScore,
                now: now
            )
            try updatedProfile.save(db)

            return (attempt, updatedProfile, adjustment)
        }
    }

    public func deleteAttempt(id: String) throws {
        try dbQueue.write { db in
            _ = try ReadingAttempt.deleteOne(db, key: id)
        }
    }

    public func fetchAttempts(mode: ReadingMode? = nil, limit: Int? = nil) throws -> [ReadingAttempt] {
        try dbQueue.read { db in
            var query = ReadingAttempt.order(Column("created_at").desc)
            if let mode {
                query = query.filter(Column("mode") == mode.rawValue)
            }
            if let limit {
                query = query.limit(limit)
            }
            return try query.fetchAll(db)
        }
    }

    public func fetchChronologicalTrendPoints(limit: Int = 40) throws -> [ReadingTrendPoint] {
        try dbQueue.read { db in
            let recentDesc = try ReadingAttempt
                .order(Column("created_at").desc)
                .limit(limit)
                .fetchAll(db)
            let chronological = recentDesc.reversed()
            return chronological.enumerated().map { idx, attempt in
                ReadingTrendPoint(
                    id: attempt.id,
                    index: idx + 1,
                    date: attempt.createdAt,
                    mode: attempt.mode,
                    rawWPM: attempt.rawWPM,
                    effectiveWPM: attempt.effectiveWPM,
                    comprehensionScore: attempt.comprehensionScore
                )
            }
        }
    }

    public func fetchOverview() throws -> ReadingOverview {
        let profiles = try fetchAllProfiles()
        let attempts = try fetchAttempts(limit: 50)
        let imported = try fetchImportedPassages()
        let trend = try fetchChronologicalTrendPoints(limit: 40)

        let total = try dbQueue.read { db in
            try ReadingAttempt.fetchCount(db)
        }
        let bestEWPM = try dbQueue.read { db in
            try Double.fetchOne(db, sql: "SELECT MAX(effective_wpm) FROM reading_attempt") ?? 0
        }
        let avgComp = try dbQueue.read { db in
            try Double.fetchOne(db, sql: "SELECT AVG(comprehension_score) FROM reading_attempt") ?? 0
        }

        return ReadingOverview(
            profilesByMode: profiles,
            recentAttempts: attempts,
            importedPassages: imported,
            bestEffectiveWPM: bestEWPM,
            averageComprehension: avgComp,
            totalDrills: total,
            trendPoints: trend
        )
    }
}
