import Foundation
import XCTest
@testable import MarginVoiceCore

final class JournalMarkdownExporterTests: XCTestCase {
    func testExportIncludesFullHistoryAndSavedProgress() throws {
        let database = try DatabaseManager()
        let start = Date(timeIntervalSince1970: 0)
        let bite = WritingCatalog.blufPyramid
        let readingStore = ReadingStore(databaseManager: database)
        let passage = try readingStore.upsertPassage(ReadingPassage(
            id: "imported-passage",
            title: "Café notes",
            source: .clipboard,
            difficulty: 3,
            wordCount: 5,
            bodyMarkdown: "A passage for reading practice.",
            expectedConcepts: ["main idea"]
        ))
        try database.dbQueue.write { db in
            let session = ThinkingSession(
                frameworkId: "retired-framework",
                frameworkName: "Retired Framework",
                category: .worryManagement,
                title: "Think *clearly*",
                intensityPre: 8,
                intensityPost: 4,
                isCompleted: true,
                createdAt: start
            )
            try session.insert(db)
            try VoiceTake(
                sessionId: session.id,
                stepId: "retired-step",
                stepIndex: 0,
                stepTitle: "Earlier step",
                roleBadge: "Reflect",
                rawTranscript: "Original take",
                editedTranscript: "First line\n\nSecond line",
                audioPath: "/local/clip.wav"
            ).insert(db)

            for index in 0..<51 {
                try WritingAttempt(
                    biteId: bite.id,
                    drillId: bite.drills[0].id,
                    inputMode: .text,
                    transcript: "Writing response \(index).",
                    audioFilename: "writing-clip.wav",
                    durationSeconds: 30,
                    rubricResultsJson: WritingAttempt.encodeRubricResults([bite.rubricCriteria[0].id: true]),
                    rubricScore: 0.75,
                    confidence: .gotIt,
                    reflectionNote: "Writing reflection",
                    createdAt: start.addingTimeInterval(Double(index + 1))
                ).insert(db)
                try ReadingAttempt(
                    passageID: passage.id,
                    mode: .guidedPacer,
                    targetWPM: 300,
                    rawWPM: 320,
                    comprehensionScore: 0.9,
                    effectiveWPM: 288,
                    chunkSize: 3,
                    readingDurationSec: 45,
                    oralTranscript: "Reading recap \(index).",
                    matchedConceptsJSON: "[\"main idea\"]",
                    createdAt: start.addingTimeInterval(Double(index + 60))
                ).insert(db)
            }
            try WritingMastery(biteId: bite.id, attemptsCount: 51, leitnerBox: 2, lastRubricScore: 0.75).insert(db)
            try ReadingProfile(mode: .guidedPacer, currentTargetWPM: 310, consecutivePassStreak: 1).insert(db)
        }

        let markdown = try JournalMarkdownExporter.export(databaseManager: database, exportedAt: start)
        XCTAssertEqual(JournalMarkdownExporter.suggestedFilename(exportedAt: start), "marginvoice-journal-1970-01-01.md")
        XCTAssertTrue(markdown.contains("Calmer or clearer in 1 of 1 check-ins"))
        XCTAssertTrue(markdown.contains("Average rubric score 75%"))
        XCTAssertTrue(markdown.contains("Average comprehension 90% · Best 288 effective WPM"))
        XCTAssertTrue(markdown.contains("Sharp · 51 attempts"))
        XCTAssertTrue(markdown.contains("Target 310 WPM · Pass streak 1"))
        XCTAssertTrue(markdown.contains("### Read · Café notes"))
        XCTAssertTrue(markdown.contains("> Reading recap 0."))
        XCTAssertTrue(markdown.contains("> Writing response 0."))
        XCTAssertTrue(markdown.contains("> Writing reflection"))
        XCTAssertTrue(markdown.contains("### Decompress · Think \\*clearly\\*"))
        XCTAssertTrue(markdown.contains("#### Earlier step · Reflect"))
        XCTAssertTrue(markdown.contains("> First line\n>\n> Second line"))
        XCTAssertFalse(markdown.contains("Original take"))
        XCTAssertFalse(markdown.contains(".wav"))
        let newest = try XCTUnwrap(markdown.range(of: "> Reading recap 50."))
        let oldest = try XCTUnwrap(markdown.range(of: "### Decompress"))
        XCTAssertLessThan(newest.lowerBound, oldest.lowerBound)
    }

    func testEmptyJournalExportsReadableReport() throws {
        let markdown = try JournalMarkdownExporter.export(databaseManager: DatabaseManager())
        XCTAssertTrue(markdown.hasPrefix("# MarginVoice Journal\n"))
        XCTAssertTrue(markdown.contains("## Progress"))
        XCTAssertTrue(markdown.contains("_No saved journal entries._"))
    }
}
