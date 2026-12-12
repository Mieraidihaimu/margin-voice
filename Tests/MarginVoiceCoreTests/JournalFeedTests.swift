import Foundation
import XCTest
@testable import MarginVoiceCore

final class JournalFeedTests: XCTestCase {
    func testJournalFeedMergesSortsFiltersAndSummarizesAcrossPillars() {
        let now = Date(timeIntervalSince1970: 1_750_000_000)
        let sessionOlder = ThinkingSession(
            id: "s1",
            frameworkId: "cbt_thought_record",
            frameworkName: "CBT Thought Record",
            category: .worryManagement,
            title: "Launch Worry",
            currentStepIndex: 4,
            intensityPre: 8,
            intensityPost: 4,
            isCompleted: true,
            createdAt: now.addingTimeInterval(-3600),
            updatedAt: now.addingTimeInterval(-3500),
            completedAt: now.addingTimeInterval(-3500)
        )
        let summaryOlder = SessionTimelineSummary(
            session: sessionOlder,
            takeCount: 2,
            totalDurationSeconds: 0,
            takeawayPreview: "Separate facts from fears."
        )

        let writingMid = WritingAttempt(
            id: "w1",
            biteId: WritingCatalog.blufPyramid.id,
            drillId: WritingCatalog.blufPyramid.drills[0].id,
            inputMode: .text,
            transcript: "Recommend delaying launch to Tuesday to fix cache eviction.",
            durationSeconds: 42,
            rubricResultsJson: "{\"bluf_1\":true,\"bluf_2\":true,\"bluf_3\":false,\"bluf_4\":true}",
            rubricScore: 0.75,
            confidence: .gotIt,
            createdAt: now.addingTimeInterval(-1800)
        )

        let passage = ReadingCatalog.all[0]
        let readingNewest = ReadingAttempt(
            id: "r1",
            passageID: passage.id,
            mode: .guidedPacer,
            targetWPM: 300,
            rawWPM: 310,
            comprehensionScore: 0.9,
            effectiveWPM: 279,
            chunkSize: 3,
            readingDurationSec: 48,
            createdAt: now
        )

        let allEntries = JournalFeed.build(
            sessions: [summaryOlder],
            writingAttempts: [writingMid],
            readingAttempts: [readingNewest],
            readingPassages: ReadingCatalog.all,
            filter: .all
        )
        XCTAssertEqual(allEntries.map(\.id), ["read-r1", "articulate-w1", "decompress-s1"])

        let articulateOnly = JournalFeed.build(
            sessions: [summaryOlder],
            writingAttempts: [writingMid],
            readingAttempts: [readingNewest],
            readingPassages: ReadingCatalog.all,
            filter: .articulate
        )
        XCTAssertEqual(articulateOnly.map(\.id), ["articulate-w1"])

        let highShiftOnly = JournalFeed.build(
            sessions: [summaryOlder],
            writingAttempts: [writingMid],
            readingAttempts: [readingNewest],
            readingPassages: ReadingCatalog.all,
            filter: .all,
            highShiftOnly: true
        )
        XCTAssertEqual(highShiftOnly.map(\.id), ["decompress-s1"])

        let summary = JournalFeed.summarize(
            sessions: [summaryOlder],
            writingAttempts: [writingMid],
            readingAttempts: [readingNewest]
        )
        XCTAssertEqual(summary.decompressCount, 1)
        XCTAssertEqual(summary.checkedInCount, 1)
        XCTAssertEqual(summary.positiveShiftCount, 1)
        XCTAssertEqual(summary.articulateCount, 1)
        XCTAssertEqual(summary.averageRubricPercent, 75)
        XCTAssertEqual(summary.readCount, 1)
        XCTAssertEqual(summary.bestEffectiveWPM, 279)
    }

    func testWritingDefaultsToTextInputMode() {
        let active = WritingActiveBite(
            bite: WritingCatalog.blufPyramid,
            drill: WritingCatalog.blufPyramid.drills[0]
        )
        XCTAssertEqual(active.inputMode, .text)
    }
}
