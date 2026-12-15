import Foundation
import XCTest
@testable import MarginVoiceCore

final class FrameworkSessionTests: XCTestCase {
    func testCatalogHasTwentyFourFrameworksWithQuestions() {
        XCTAssertEqual(FrameworkCatalog.all.count, 24)
        XCTAssertEqual(Set(FrameworkCatalog.all.map(\.id)).count, 24)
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

    func testSpecificEmotionGuidesAreDiscoverableByTopicNameAndEverydayPhrases() {
        let filter = FrameworkPickerFilter.category(.specificEmotions)
        let expected: [(ThinkingFramework, [String])] = [
            (FrameworkCatalog.love, ["tenderness", "my heart feels full"]),
            (FrameworkCatalog.hate, ["resentment", "I can’t stand them"]),
            (FrameworkCatalog.jealousy, ["envy", "left out"]),
            (FrameworkCatalog.disappointment, ["disappointments", "let down"]),
            (FrameworkCatalog.fear, ["afraid", "I’m scared."]),
            (FrameworkCatalog.wonder, ["I feel wonder", "I feel awe"])
        ]

        XCTAssertTrue(FrameworkPickerFilter.allCases.contains(filter))
        XCTAssertEqual(FrameworkCatalog.filtered(filter: filter), expected.map { $0.0 })
        for (framework, queries) in expected {
            XCTAssertEqual(framework.category.checkInStyle, .emotionalClarity)
            XCTAssertEqual(FrameworkCatalog.framework(withId: framework.id), framework)
            XCTAssertEqual(FrameworkCatalog.filtered(query: framework.name).first, framework)
            for query in queries {
                XCTAssertTrue(FrameworkCatalog.filtered(filter: filter, query: query).contains(framework), query)
                XCTAssertTrue(FrameworkCatalog.matches(framework, query: query), query)
            }
        }
        XCTAssertEqual(FrameworkCatalog.fear.steps.first?.roleBadge, "Safety")
    }

    func testEmotionalClarityPersistsAndAppearsInJournalAndExports() throws {
        let database = try DatabaseManager(path: nil)
        let store = SessionStore(databaseManager: database)
        let style = CheckInStyle.emotionalClarity
        XCTAssertEqual(style.defaultPostRating(fromPre: 3), 3)
        XCTAssertEqual(style.defaultPostRating(fromPre: nil), 5)
        XCTAssertFalse(style.isPositiveShift(pre: 8, post: 4))
        XCTAssertFalse(style.isPositiveShift(pre: 5, post: 5))
        XCTAssertTrue(style.isPositiveShift(pre: 3, post: 8))
        XCTAssertFalse(style.isSignificantShift(delta: -4))
        XCTAssertTrue(style.isSignificantShift(delta: 5))

        let love = FrameworkCatalog.love
        let loveSession = try store.createSession(framework: love, intensityPre: 3)
        _ = try store.addVoiceTake(
            sessionId: loveSession.id,
            step: love.steps[0],
            transcript: "The small kindness made me feel loved.",
            durationSeconds: 0
        )
        _ = try store.completeSession(sessionId: loveSession.id, intensityPost: 8)

        let wonder = FrameworkCatalog.wonder
        let wonderSession = try store.createSession(framework: wonder, intensityPre: 8)
        _ = try store.addVoiceTake(
            sessionId: wonderSession.id,
            step: wonder.steps[0],
            transcript: "I kept watching the light on the water.",
            durationSeconds: 0
        )
        _ = try store.completeSession(sessionId: wonderSession.id, intensityPost: 4)

        let detail = try store.fetchSessionDetail(sessionId: loveSession.id)
        XCTAssertEqual(detail.session.category, .specificEmotions)
        XCTAssertEqual(detail.session.intensityDelta, 5)
        let sessionMarkdown = SessionMarkdownExporter.export(detail: detail)
        XCTAssertTrue(sessionMarkdown.contains("category: \"Specific Emotions\""))
        XCTAssertTrue(sessionMarkdown.contains("\nemotional_clarity_pre: 3"))
        XCTAssertTrue(sessionMarkdown.contains("\nemotional_clarity_post: 8"))
        XCTAssertTrue(sessionMarkdown.contains("\nemotional_clarity_delta: 5"))
        XCTAssertTrue(sessionMarkdown.contains("**Emotional Clarity Shift:** 3/10 → 8/10 (+5)"))
        XCTAssertFalse(sessionMarkdown.contains("\nclarity_pre:"))
        XCTAssertFalse(sessionMarkdown.contains("\nintensity_pre:"))

        let summaries = try store.fetchTimelineSummaries(category: .specificEmotions)
        XCTAssertEqual(summaries.count, 2)
        let highShiftEntries = JournalFeed.build(
            sessions: summaries,
            writingAttempts: [],
            readingAttempts: [],
            readingPassages: [],
            highShiftOnly: true
        )
        XCTAssertEqual(highShiftEntries.compactMap { $0.decompressSummary?.session.id }, [loveSession.id])

        let journalMarkdown = try JournalMarkdownExporter.export(databaseManager: database)
        XCTAssertTrue(journalMarkdown.contains("Calmer or clearer in 1 of 2 check-ins"))
        XCTAssertTrue(journalMarkdown.contains("**Emotional Clarity before** · 3/10"))
        XCTAssertTrue(journalMarkdown.contains("**Emotional Clarity after** · 8/10"))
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
