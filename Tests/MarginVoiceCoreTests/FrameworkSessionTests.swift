import Foundation
import XCTest
@testable import MarginVoiceCore

final class FrameworkSessionTests: XCTestCase {
    func testCatalogHasEighteenEvidenceBasedFrameworksWithQuestions() {
        XCTAssertEqual(FrameworkCatalog.all.count, 18)
        XCTAssertEqual(Set(FrameworkCatalog.all.map(\.id)).count, 18)
        XCTAssertEqual(FrameworkCatalog.frameworks(in: .ideaExploration).count, 4)
        for category in FrameworkCategory.allCases {
            XCTAssertFalse(FrameworkCatalog.frameworks(in: category).isEmpty)
        }
        for framework in FrameworkCatalog.all {
            XCTAssertFalse(framework.steps.isEmpty)
            XCTAssertEqual(Set(framework.steps.map(\.id)).count, framework.steps.count)
            for (offset, step) in framework.steps.enumerated() {
                XCTAssertEqual(step.stepNumber, offset + 1)
                XCTAssertGreaterThanOrEqual(step.explorationQuestions.count, 2)
                XCTAssertFalse(step.articulationCue.isEmpty)
            }
        }
    }

    func testSessionStoreMultiTakeWorkflowAndCompletion() throws {
        let db = try DatabaseManager(path: nil)
        let store = SessionStore(databaseManager: db)
        let cbt = FrameworkCatalog.cbtThoughtRecord

        let session = try store.createSession(
            framework: cbt,
            title: "Release Anxiety",
            intensityPre: 8
        )
        XCTAssertEqual(session.intensityPre, 8)
        XCTAssertFalse(session.isCompleted)

        let take1 = try store.addVoiceTake(
            sessionId: session.id,
            step: cbt.steps[0],
            promptQuestion: cbt.steps[0].explorationQuestions[0],
            transcript: "Got an unexpected bug report right before shipping.",
            durationSeconds: 5.2,
            whisperModel: "openai_whisper-base.en"
        )
        let take2 = try store.addVoiceTake(
            sessionId: session.id,
            step: cbt.steps[0],
            promptQuestion: nil,
            transcript: "Actually, only one edge case is affected.",
            durationSeconds: 3.1,
            whisperModel: "openai_whisper-base.en"
        )
        XCTAssertNotEqual(take1.id, take2.id)

        _ = try store.updateVoiceTakeTranscript(
            takeId: take2.id,
            editedTranscript: "Only one narrow edge case is affected."
        )
        _ = try store.updateCurrentStep(sessionId: session.id, stepIndex: 4)
        let completed = try store.completeSession(sessionId: session.id, intensityPost: 4)
        XCTAssertTrue(completed.isCompleted)
        XCTAssertEqual(completed.intensityDelta, -4)

        let detail = try store.fetchSessionDetail(sessionId: session.id)
        XCTAssertEqual(detail.takes(forStepId: cbt.steps[0].id).count, 2)
        XCTAssertEqual(detail.takes(forStepId: cbt.steps[0].id)[1].editedTranscript, "Only one narrow edge case is affected.")
        XCTAssertEqual(detail.totalDuration, 8.3, accuracy: 0.01)

        let summaries = try store.fetchTimelineSummaries(category: .worryManagement)
        XCTAssertEqual(summaries.count, 1)
        XCTAssertEqual(summaries[0].takeCount, 2)

        try store.deleteVoiceTake(takeId: take1.id)
        XCTAssertEqual(try store.fetchSessionDetail(sessionId: session.id).takes.count, 1)
    }

    func testEmptySessionsAreExcludedFromTimelineAndDeletedWhenEmpty() throws {
        let db = try DatabaseManager(path: nil)
        let store = SessionStore(databaseManager: db)
        let cbt = FrameworkCatalog.cbtThoughtRecord

        let emptySession = try store.createSession(framework: cbt, title: "Empty Draft")
        XCTAssertTrue(try store.fetchTimelineSummaries().isEmpty)
        XCTAssertEqual(try store.fetchTimelineSummaries(includeEmpty: true).count, 1)

        _ = try store.addVoiceTake(
            sessionId: emptySession.id,
            step: cbt.steps[0],
            transcript: "Now it has a note.",
            durationSeconds: 2.0
        )
        XCTAssertEqual(try store.fetchTimelineSummaries().count, 1)
        XCTAssertFalse(try store.deleteSessionIfEmpty(sessionId: emptySession.id))

        let toDiscard = try store.createSession(framework: cbt, title: "Never Spoken")
        XCTAssertTrue(try store.deleteSessionIfEmpty(sessionId: toDiscard.id))
        XCTAssertEqual(try store.fetchTimelineSummaries(includeEmpty: true).count, 1)
    }

    func testSessionMarkdownExporterProducesFrontmatterAndTakeaway() throws {
        let db = try DatabaseManager(path: nil)
        let store = SessionStore(databaseManager: db)
        let rain = FrameworkCatalog.rainEmotionalCheckIn

        let session = try store.createSession(framework: rain, title: "Afternoon Reset", intensityPre: 7)
        _ = try store.addVoiceTake(
            sessionId: session.id,
            step: rain.steps[0],
            transcript: "Feeling scattered and tight in my chest.",
            durationSeconds: 4.0
        )
        _ = try store.addVoiceTake(
            sessionId: session.id,
            step: rain.steps[3],
            transcript: "Take a ten minute walk before opening Slack.",
            durationSeconds: 3.5
        )
        _ = try store.completeSession(sessionId: session.id, intensityPost: 3)

        let detail = try store.fetchSessionDetail(sessionId: session.id)
        let md = SessionMarkdownExporter.export(detail: detail)

        XCTAssertTrue(md.contains("framework: \"RAIN Emotional Check-In\""))
        XCTAssertTrue(md.contains("intensity_pre: 7"))
        XCTAssertTrue(md.contains("intensity_post: 3"))
        XCTAssertTrue(md.contains("intensity_delta: -4"))
        XCTAssertTrue(md.contains("> **Takeaway (Nurture):** Take a ten minute walk before opening Slack."))
        XCTAssertTrue(md.contains("## 1. Recognize (Notice)"))
        XCTAssertTrue(md.contains("## 4. Nurture (Care)"))
    }

    func testIdeaExplorationClarityCheckInAutoTitleAndMarkdownExport() throws {
        let db = try DatabaseManager(path: nil)
        let store = SessionStore(databaseManager: db)
        let seed = FrameworkCatalog.seedUnpacking

        let session = try store.createSession(framework: seed, intensityPre: 3)
        XCTAssertEqual(session.category, .ideaExploration)
        XCTAssertEqual(session.category.checkInStyle, .clarity)

        _ = try store.addVoiceTake(
            sessionId: session.id,
            step: seed.steps[0],
            transcript: "Offline-first voice diffing for notes. Imagine seeing how a spoken draft evolved over time.",
            durationSeconds: 5.0
        )
        _ = try store.addVoiceTake(
            sessionId: session.id,
            step: seed.steps[3],
            transcript: "Prototype append-only timestamped takes on a single step and inspect the Markdown output.",
            durationSeconds: 4.5
        )
        let completed = try store.completeSession(sessionId: session.id, intensityPost: 8)
        XCTAssertEqual(completed.intensityDelta, 5)
        XCTAssertTrue(seed.category.checkInStyle.isPositiveShift(pre: 3, post: 8))
        XCTAssertTrue(seed.category.checkInStyle.isSignificantShift(delta: 5))

        let detail = try store.fetchSessionDetail(sessionId: session.id)
        XCTAssertEqual(detail.session.title, "Offline-first voice diffing for notes")
        XCTAssertTrue(SessionMarkdownExporter.suggestedFilename(for: detail.session).hasPrefix("offline-first-voice-diffing-for-notes-"))

        let md = SessionMarkdownExporter.export(detail: detail)
        XCTAssertTrue(md.contains("category: \"Idea Exploration\""))
        XCTAssertTrue(md.contains("clarity_pre: 3"))
        XCTAssertTrue(md.contains("clarity_post: 8"))
        XCTAssertTrue(md.contains("clarity_delta: 5"))
        XCTAssertTrue(md.contains("- **Clarity Shift:** 3/10 → 8/10 (+5)"))
        XCTAssertTrue(md.contains("> **Core Thesis & Next Move (The Pull Test):** Prototype append-only timestamped takes on a single step and inspect the Markdown output."))
    }
}
