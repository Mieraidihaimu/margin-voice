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

    func testSymptomSearchAndFiltersAcrossCatalog() {
        for framework in FrameworkCatalog.all {
            XCTAssertFalse(framework.triggerKeywords.isEmpty, "Missing triggerKeywords on \(framework.id)")
        }

        let somaticMatches = FrameworkCatalog.filtered(query: "tight chest")
        XCTAssertTrue(somaticMatches.contains(where: { $0.id == "somatic-vocal-reset" }))

        let worstCaseMatches = FrameworkCatalog.filtered(query: "worst case")
        XCTAssertTrue(worstCaseMatches.contains(where: { $0.id == "decatastrophizing-control-audit" }))

        let quickItems = FrameworkCatalog.filtered(filter: .quick)
        XCTAssertFalse(quickItems.isEmpty)
        XCTAssertTrue(quickItems.allSatisfy { $0.estimatedMinutes <= 5 })

        let pinnedOrdered = FrameworkCatalog.filtered(
            filter: .pinned,
            pinnedIds: ["minimum-viable-bet", "somatic-vocal-reset"]
        )
        XCTAssertEqual(pinnedOrdered.map(\.id), ["minimum-viable-bet", "somatic-vocal-reset"])
    }

    func testPinnedFrameworkStoreAndEveningQuickAccessNudge() {
        let suiteName = "marginvoice.tests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let initial = PinnedFrameworkStore.loadPinnedIds(userDefaults: defaults)
        XCTAssertEqual(initial, PinnedFrameworkStore.starterIds)

        // Removing all starter pins preserves the empty customized selection.
        for id in initial {
            _ = PinnedFrameworkStore.togglePin(frameworkId: id, userDefaults: defaults)
        }
        XCTAssertTrue(PinnedFrameworkStore.loadPinnedIds(userDefaults: defaults).isEmpty)

        // Pinning a specific protocol persists in order.
        let updated = PinnedFrameworkStore.togglePin(frameworkId: "pre-mortem-second-order", userDefaults: defaults)
        XCTAssertEqual(updated, ["pre-mortem-second-order"])

        // Evening nudge surfaces Evening Brain Dump after 8 PM if not completed today.
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let eveningDate = calendar.date(from: DateComponents(year: 2026, month: 12, day: 2, hour: 21, minute: 0))!
        let quickEvening = PinnedFrameworkStore.quickAccessFrameworks(
            from: FrameworkCatalog.all,
            pinnedIds: updated,
            usageStats: [:],
            now: eveningDate,
            calendar: calendar
        )
        XCTAssertEqual(quickEvening.map(\.id), ["pre-mortem-second-order", "evening-brain-dump"])
    }

    func testUsageStatsAndResumeCandidateIgnoreEmptySessions() throws {
        let db = try DatabaseManager(path: nil)
        let store = SessionStore(databaseManager: db)
        let cbt = FrameworkCatalog.cbtThoughtRecord
        let seed = FrameworkCatalog.seedUnpacking

        // Completed CBT sessions (2x) produce formatted intensity stats.
        let s1 = try store.createSession(framework: cbt, title: "Worry 1", intensityPre: 8)
        _ = try store.addVoiceTake(sessionId: s1.id, step: cbt.steps[0], transcript: "Take 1", durationSeconds: 2.0)
        _ = try store.completeSession(sessionId: s1.id, intensityPost: 5)

        let s2 = try store.createSession(framework: cbt, title: "Worry 2", intensityPre: 7)
        _ = try store.addVoiceTake(sessionId: s2.id, step: cbt.steps[0], transcript: "Take 2", durationSeconds: 2.0)
        _ = try store.completeSession(sessionId: s2.id, intensityPost: 4)

        // Empty incomplete session should be ignored as a resume candidate.
        _ = try store.createSession(framework: seed, title: "Empty draft")
        XCTAssertNil(try store.fetchResumeCandidate())

        // Incomplete session with at least one take should be surfaced.
        let activeSeed = try store.createSession(framework: seed, title: "Active seed")
        _ = try store.addVoiceTake(sessionId: activeSeed.id, step: seed.steps[0], transcript: "Initial hunch", durationSeconds: 3.0)
        _ = try store.updateCurrentStep(sessionId: activeSeed.id, stepIndex: 1)

        let resume = try store.fetchResumeCandidate()
        XCTAssertEqual(resume?.session.id, activeSeed.id)
        XCTAssertEqual(resume?.currentStepNumber, 2)
        XCTAssertEqual(resume?.totalSteps, seed.steps.count)

        let stats = try store.fetchFrameworkUsageStats()
        let cbtStats = try XCTUnwrap(stats[cbt.id])
        XCTAssertEqual(cbtStats.completedCount, 2)
        XCTAssertEqual(cbtStats.formattedDelta(for: .intensity), "Avg −3 intensity")

        let syntheticStats: [String: FrameworkUsageStats] = [
            cbt.id: FrameworkUsageStats(frameworkId: cbt.id, completedCount: 2, lastUsedAt: Date(timeIntervalSince1970: 1_000), avgDelta: -3),
            seed.id: FrameworkUsageStats(frameworkId: seed.id, completedCount: 0, lastUsedAt: Date(timeIntervalSince1970: 2_000), avgDelta: nil)
        ]
        let recentFrameworks = FrameworkCatalog.filtered(filter: .recent, usageStats: syntheticStats)
        XCTAssertEqual(recentFrameworks.map(\.id), [seed.id, cbt.id])
    }

    func testTextOnlyNoteCreationAndMarkdownExport() throws {
        let db = try DatabaseManager(path: nil)
        let store = SessionStore(databaseManager: db)
        let rain = FrameworkCatalog.rainEmotionalCheckIn

        let session = try store.createSession(framework: rain, title: "Quiet Room Check-In", intensityPre: 6)
        let note = try store.addVoiceTake(
            sessionId: session.id,
            step: rain.steps[0],
            promptQuestion: rain.steps[0].explorationQuestions[0],
            transcript: "Feeling tense before the design review, mostly worried about timeline scope.",
            audioPath: nil,
            durationSeconds: 0,
            whisperModel: nil
        )
        XCTAssertNil(note.audioPath)
        XCTAssertEqual(note.durationSeconds, 0)
        XCTAssertNil(note.whisperModel)

        let detail = try store.fetchSessionDetail(sessionId: session.id)
        XCTAssertEqual(detail.takes.count, 1)
        let md = SessionMarkdownExporter.export(detail: detail)
        XCTAssertTrue(md.contains("Feeling tense before the design review, mostly worried about timeline scope."))
        XCTAssertTrue(md.contains("_No entry recorded for this step._"))
    }
}
