import Foundation
import XCTest
@testable import MarginVoiceCore

final class WritingPracticeTests: XCTestCase {
    func testCatalogIntegrity() {
        let catalog = WritingCatalog.all
        XCTAssertEqual(catalog.count, 16)
        XCTAssertEqual(Set(catalog.map(\.id)).count, catalog.count)
        XCTAssertEqual(Set(catalog.map(\.slug)).count, catalog.count)

        for pillar in WritingPillar.allCases {
            XCTAssertFalse(WritingCatalog.bites(in: pillar).isEmpty, "Pillar \(pillar) should not be empty")
        }

        for bite in catalog {
            XCTAssertFalse(bite.mentalModel.isEmpty)
            XCTAssertLessThanOrEqual(bite.mentalModel.count, 140, "Mental model too long for \(bite.id)")
            XCTAssertFalse(bite.beforeExample.isEmpty)
            XCTAssertFalse(bite.afterSegments.isEmpty)
            XCTAssertEqual(Set(bite.afterSegments.map(\.id)).count, bite.afterSegments.count)
            XCTAssertGreaterThanOrEqual(bite.rubricCriteria.count, 3)
            XCTAssertEqual(Set(bite.rubricCriteria.map(\.id)).count, bite.rubricCriteria.count)
            XCTAssertGreaterThanOrEqual(bite.drills.count, 3)
            XCTAssertEqual(Set(bite.drills.map(\.id)).count, bite.drills.count)

            for drill in bite.drills {
                XCTAssertEqual(drill.biteId, bite.id)
                XCTAssertTrue([45, 60].contains(drill.targetSeconds))
                XCTAssertGreaterThan(drill.minSentences, 0)
                XCTAssertGreaterThanOrEqual(drill.maxSentences, drill.minSentences)
                XCTAssertFalse(drill.prompt.isEmpty)
            }
        }
    }

    func testWritingTargetsAndWorkedExamples() {
        XCTAssertEqual(WritingCatalog.activeVoice.drills[0].sentenceTarget, "1 sentence")
        XCTAssertEqual(WritingCatalog.knownToNew.drills[0].sentenceTarget, "2 sentences")
        XCTAssertEqual(WritingCatalog.blufPyramid.drills[0].sentenceTarget, "3–4 sentences")

        for pillar in [WritingPillar.biteSizeWriting, .outlinesAndStructure] {
            let bites = WritingCatalog.bites(in: pillar)
            XCTAssertEqual(bites.count, 4)
            for bite in bites {
                let example = bite.afterSegments.map(\.text).joined(separator: " ")
                let sentences = WritingScheduler.sentenceCount(in: example)
                for drill in bite.drills {
                    XCTAssertEqual(sentences, drill.minSentences, drill.id)
                    XCTAssertEqual(sentences, drill.maxSentences, drill.id)
                }
            }
        }
    }

    @MainActor
    func testWritingFiltersAndPracticeAcrossScales() throws {
        let state = WritingPracticeState(
            databaseManager: try DatabaseManager(path: nil),
            transcriber: WhisperTranscriber()
        )
        for bite in [WritingCatalog.activeVoice, WritingCatalog.reverseOutline] {
            state.selectedPillarFilter = bite.pillar
            state.searchText = bite.title
            XCTAssertEqual(state.filteredBites, [bite])
            state.startBite(bite)
            state.advanceToDrill()
            let response = bite.afterSegments.map(\.text).joined(separator: " ")
            state.activeBite?.draftText = response
            state.submitTextDrill()
            let attempt = try XCTUnwrap(state.completeAudit(confidence: .gotIt))
            XCTAssertEqual(attempt.biteId, bite.id)
            let markdown = state.markdown(for: attempt)
            let promptLines = bite.drills[0].prompt.components(separatedBy: "\n")
            XCTAssertTrue(markdown.contains(promptLines.map { "> \($0)" }.joined(separator: "\n")))
            state.startBite(bite)
            XCTAssertEqual(state.activeBite?.drill, bite.drills[1])
            state.closeActiveBite()
        }
        XCTAssertEqual(state.overview.totalAttempts, 2)
    }

    func testSchedulerDeterminismAndEdgeCases() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let baseDate = Date(timeIntervalSince1970: 1_700_000_000)

        let fumbledFromBox3 = WritingScheduler.nextReview(
            currentBox: 3,
            confidence: .fumbled,
            from: baseDate,
            calendar: calendar
        )
        XCTAssertEqual(fumbledFromBox3.box, 0)
        XCTAssertEqual(fumbledFromBox3.intervalDays, 1)
        XCTAssertEqual(
            fumbledFromBox3.nextReviewAt,
            calendar.date(byAdding: .day, value: 1, to: baseDate)
        )

        let gotItFromBox0 = WritingScheduler.nextReview(
            currentBox: 0,
            confidence: .gotIt,
            from: baseDate,
            calendar: calendar
        )
        XCTAssertEqual(gotItFromBox0.box, 1)
        XCTAssertEqual(gotItFromBox0.intervalDays, 3)

        let autoFromBox0 = WritingScheduler.nextReview(
            currentBox: 0,
            confidence: .automatic,
            from: baseDate,
            calendar: calendar
        )
        XCTAssertEqual(autoFromBox0.box, 2)
        XCTAssertEqual(autoFromBox0.intervalDays, 7)

        let autoCappedAtBox4 = WritingScheduler.nextReview(
            currentBox: 3,
            confidence: .automatic,
            from: baseDate,
            calendar: calendar
        )
        XCTAssertEqual(autoCappedAtBox4.box, 4)
        XCTAssertEqual(autoCappedAtBox4.intervalDays, 30)
        XCTAssertEqual(
            autoCappedAtBox4.nextReviewAt,
            calendar.date(byAdding: .day, value: 30, to: baseDate)
        )
    }

    func testRubricScoringHandlesPartialAllEmptyAndZero() {
        let criteria = WritingCatalog.blufPyramid.rubricCriteria
        XCTAssertEqual(criteria.count, 4)

        let allPass = Dictionary(uniqueKeysWithValues: criteria.map { ($0.id, true) })
        XCTAssertEqual(WritingScheduler.rubricScore(results: allPass, criteria: criteria), 1.0, accuracy: 0.0001)

        let allFail = Dictionary(uniqueKeysWithValues: criteria.map { ($0.id, false) })
        XCTAssertEqual(WritingScheduler.rubricScore(results: allFail, criteria: criteria), 0.0, accuracy: 0.0001)

        let partial = [criteria[0].id: true, criteria[1].id: false, criteria[2].id: true]
        XCTAssertEqual(WritingScheduler.rubricScore(results: partial, criteria: criteria), 0.5, accuracy: 0.0001)

        let emptyScore = WritingScheduler.rubricScore(results: ["x": true], criteria: [])
        XCTAssertFalse(emptyScore.isNaN)
        XCTAssertEqual(emptyScore, 0.0, accuracy: 0.0001)
    }

    func testStoreRoundTripMasteryAndUpNextQueuePriority() throws {
        let db = try DatabaseManager(path: nil)
        let store = WritingStore(databaseManager: db)

        let bluf = WritingCatalog.blufPyramid
        let scqa = WritingCatalog.scqa
        let prep = WritingCatalog.prep

        let tenDaysAgo = Date(timeIntervalSinceNow: -10 * 86_400)
        let yesterday = Date(timeIntervalSinceNow: -86_400)
        let now = Date()

        // 1. Save an old BLUF attempt (automatic -> 7d interval from 10 days ago => overdue!)
        let (_, blufMastery) = try store.saveAttempt(
            bite: bluf,
            drill: bluf.drills[0],
            inputMode: .voice,
            transcript: "Recommend moving Friday's launch to Tuesday due to cache leak.",
            durationSeconds: 38.4,
            rubricResults: [bluf.rubricCriteria[0].id: true, bluf.rubricCriteria[1].id: true],
            confidence: .automatic,
            reflectionNote: "Keep reason 2 tighter.",
            createdAt: tenDaysAgo
        )
        XCTAssertEqual(blufMastery.attemptsCount, 1)
        XCTAssertEqual(blufMastery.leitnerBox, 2)
        XCTAssertTrue(blufMastery.isSharp)
        XCTAssertTrue(blufMastery.isDue(at: now))

        // 2. Save a recent SCQA attempt (gotIt -> +1 box => 3d from yesterday => not yet due)
        let (scqaAttempt, scqaMastery) = try store.saveAttempt(
            bite: scqa,
            drill: scqa.drills[0],
            inputMode: .text,
            transcript: "Our CI runs smoothly today. However flaky UI tests block deploys. How do we regain trust? Dedicate 3 days to stabilization.",
            durationSeconds: 42.0,
            rubricResults: [scqa.rubricCriteria[0].id: true, scqa.rubricCriteria[1].id: true, scqa.rubricCriteria[2].id: true],
            confidence: .gotIt,
            createdAt: yesterday
        )
        XCTAssertEqual(scqaMastery.attemptsCount, 1)
        XCTAssertEqual(scqaMastery.leitnerBox, 1)
        XCTAssertFalse(scqaMastery.isDue(at: now))
        XCTAssertEqual(scqaAttempt.rubricScore, 1.0, accuracy: 0.0001)

        // 3. Queue priority: Overdue BLUF -> Unstarted PREP/others -> Upcoming SCQA
        let queue = try store.fetchUpNextQueue(now: now)
        XCTAssertEqual(queue.count, WritingCatalog.all.count)
        XCTAssertEqual(queue.first?.bite.id, bluf.id)
        XCTAssertEqual(queue.first?.reason, .dueReview)
        // Rotates to drill[1] since drill[0] was attempted last
        XCTAssertEqual(queue.first?.recommendedDrill.id, bluf.drills[1].id)

        XCTAssertEqual(queue.last?.bite.id, scqa.id)
        XCTAssertEqual(queue.last?.reason, .upcomingReview)

        let prepIndex = queue.firstIndex { $0.bite.id == prep.id }
        let scqaIndex = queue.firstIndex { $0.bite.id == scqa.id }
        XCTAssertNotNil(prepIndex)
        XCTAssertNotNil(scqaIndex)
        XCTAssertLessThan(prepIndex!, scqaIndex!)

        // 4. Overview stats & trend points
        let overview = try store.fetchOverview(now: now)
        XCTAssertEqual(overview.totalBites, WritingCatalog.all.count)
        XCTAssertEqual(overview.sharpCount, 1)
        XCTAssertEqual(overview.dueCount, 1)
        XCTAssertEqual(overview.totalAttempts, 2)
        XCTAssertEqual(overview.trendPoints.count, 2)
        XCTAssertEqual(overview.trendPoints[0].rubricScore, 0.5, accuracy: 0.0001)
        XCTAssertEqual(overview.trendPoints[1].rubricScore, 1.0, accuracy: 0.0001)

        // 5. Delete attempt
        try store.deleteAttempt(id: scqaAttempt.id)
        XCTAssertEqual(try store.fetchAttempts().count, 1)
    }

    func testMarkdownExporterFormatting() {
        let bite = WritingCatalog.prep
        let drill = bite.drills[0]
        let results: [String: Bool] = [
            bite.rubricCriteria[0].id: true,
            bite.rubricCriteria[1].id: false,
            bite.rubricCriteria[2].id: true
        ]
        let attempt = WritingAttempt(
            biteId: bite.id,
            drillId: drill.id,
            inputMode: .voice,
            transcript: "We should hold AI auto-replies until v2. Trust requires deterministic edits first.",
            durationSeconds: 34,
            rubricResultsJson: WritingAttempt.encodeRubricResults(results),
            rubricScore: 2.0 / 3.0,
            confidence: .gotIt,
            reflectionNote: "Add a concrete user example next take.",
            createdAt: Date(timeIntervalSince1970: 1_700_000_000)
        )

        let markdown = WritingMarkdownExporter.export(attempt: attempt, bite: bite, drill: drill)
        XCTAssertTrue(markdown.contains("framework: \"PREP\""))
        XCTAssertTrue(markdown.contains("input_mode: \"voice\""))
        XCTAssertTrue(markdown.contains("## Drill Prompt: \(drill.title)"))
        XCTAssertTrue(markdown.contains("We should hold AI auto-replies until v2."))
        XCTAssertTrue(markdown.contains("- [x] \(bite.rubricCriteria[0].question)"))
        XCTAssertTrue(markdown.contains("- [ ] \(bite.rubricCriteria[1].question)"))
        XCTAssertTrue(markdown.contains("- [x] \(bite.rubricCriteria[2].question)"))
        XCTAssertTrue(markdown.contains("## Micro-Reflection"))
        XCTAssertTrue(markdown.contains("Add a concrete user example next take."))
    }
}
