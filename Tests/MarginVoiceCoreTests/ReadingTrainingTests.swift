import Foundation
import XCTest
@testable import MarginVoiceCore

final class ReadingTrainingTests: XCTestCase {
    // MARK: - ReadingChunkerTests

    func testChunkerRespectsChunkSizePunctuationMultipliersAndORP() {
        let markdown = """
        ## Fast Reading

        First, eyes jump rapidly; comprehension happens during pauses. Then readers move forward!
        """
        let chunks = ReadingChunker.chunk(markdown: markdown, chunkSize: 3)

        XCTAssertFalse(chunks.isEmpty)
        for chunk in chunks where !chunk.isVisualBlockPause {
            XCTAssertGreaterThanOrEqual(chunk.wordCount, 1)
            XCTAssertLessThanOrEqual(chunk.wordCount, 3)
            XCTAssertGreaterThanOrEqual(chunk.orpIndex, 0)
            XCTAssertLessThan(chunk.orpIndex, max(1, chunk.text.count))
        }

        // Heading ends a block -> 2.2 multiplier
        XCTAssertEqual(chunks.first?.pauseMultiplier, 2.2)

        // Check comma / semicolon (1.4), sentence end (1.8), block end (2.2)
        let commaOrSemicolon = chunks.first { $0.text.hasSuffix(",") || $0.text.hasSuffix(";") }
        XCTAssertEqual(commaOrSemicolon?.pauseMultiplier, 1.4)

        let midSentenceEnd = chunks.first { $0.text.hasSuffix(".") && $0.id != chunks.last?.id }
        XCTAssertEqual(midSentenceEnd?.pauseMultiplier, 1.8)

        XCTAssertEqual(chunks.last?.pauseMultiplier, 2.2)

        // Ensure chunks do not straddle sentence boundaries
        let sentenceIndices = chunks.map(\.sentenceIndex)
        XCTAssertEqual(sentenceIndices, sentenceIndices.sorted())
        XCTAssertGreaterThan(sentenceIndices.last ?? 0, 0)
    }

    func testSingleWordORPSelectionSkipsLeadingQuotesAndCapsOneWordPerChunk() {
        let chunks = ReadingChunker.chunk(
            markdown: "\"Focus\" accelerates comprehension, reliably.",
            chunkSize: 1
        )
        XCTAssertEqual(chunks.count, 4)
        XCTAssertTrue(chunks.allSatisfy { $0.wordCount == 1 })

        let quoted = chunks[0]
        let chars = Array(quoted.text)
        XCTAssertEqual(chars[quoted.orpIndex], "o")
        XCTAssertTrue(ReadingMode.singleWordORP.locksSingleWord)
        XCTAssertTrue(ReadingMode.singleWordORP.usesRSVPStage)
    }

    func testSemanticChunkingKeepsPrepositionalAndDeterminerPhrasesIntact() {
        let text = "Most readers assume their eyes sweep smoothly across a line of print."
        let semantic = ReadingChunker.chunk(
            markdown: text,
            chunkSize: 3,
            strategy: .semantic
        )
        let fixed = ReadingChunker.chunk(
            markdown: text,
            chunkSize: 3,
            strategy: .fixed
        )

        XCTAssertFalse(semantic.isEmpty)
        XCTAssertTrue(semantic.allSatisfy { $0.wordCount >= 1 && $0.wordCount <= 3 })

        // Semantic chunking should never strand a dangling determiner or preposition at the end of a chunk
        let danglingTokens: Set<String> = ["a", "an", "the", "of", "in", "on", "to", "for", "across", "their"]
        for chunk in semantic {
            let lastWord = chunk.text.split(separator: " ").last?.lowercased() ?? ""
            XCTAssertFalse(danglingTokens.contains(lastWord), "Unexpected dangling token in chunk: '\(chunk.text)'")
        }

        // Semantic should differ from rigid fixed 3-word splits on this sentence
        XCTAssertNotEqual(semantic.map(\.text), fixed.map(\.text))
        XCTAssertTrue(semantic.contains(where: { $0.text == "across a line" || $0.text == "of print." }))
    }

    func testChunkerCollapsesCodeBlocksAndPreservesAnchorBlockIDs() {
        let markdown = """
        ## Core Idea

        Paragraph one explains the concept.

        ```swift
        let x = 42
        ```

        Paragraph two concludes clearly.
        """
        let parsed = DocumentParser.parseText(markdown, title: "Code Test", sourceKind: .markdown)
        let chunks = ReadingChunker.chunk(document: parsed, chunkSize: 3, collapseCodeBlocks: true)

        let codePause = chunks.first(where: \.isVisualBlockPause)
        XCTAssertNotNil(codePause)
        XCTAssertEqual(codePause?.wordCount, 1)
        XCTAssertEqual(codePause?.pauseMultiplier, 1.8)

        let resolver = AnchorResolver()
        for chunk in chunks {
            let resolved = resolver.resolveActiveBlock(
                blocks: parsed.blocks,
                selectedBlockKey: chunk.blockID,
                visibleBlockKeys: []
            )
            XCTAssertEqual(resolved?.stableKey, chunk.blockID)
        }
    }

    func testLongPassageSplitsIntoChaptersAndExtractsConcepts() {
        let paragraph = Array(repeating: "Neural networks optimize inference latency on local hardware.", count: 25).joined(separator: " ")
        let markdown = """
        # Architecture Overview

        \(paragraph)

        ## Memory Budgets

        \(paragraph)

        ## Quantization Pipeline

        \(paragraph)
        """
        let parsed = DocumentParser.parseText(markdown, title: "Long Doc", sourceKind: .markdown)
        let passage = ReadingChunker.makeImportedPassage(from: parsed, source: .importedDocument)
        XCTAssertGreaterThan(passage.wordCount, 500)
        XCTAssertFalse(passage.expectedConcepts.isEmpty)

        let chapters = ReadingChunker.splitIntoChaptersIfLong(passage, targetWords: 220)
        XCTAssertGreaterThan(chapters.count, 1)
    }

    // MARK: - ReadingPacerEngineTests

    func testPacerChunkDurationFormulaAndRewind() {
        let normalChunk = TextChunk(
            id: 0,
            text: "quick brown fox",
            wordCount: 3,
            pauseMultiplier: 1.0,
            orpIndex: 2,
            blockID: "b1",
            sentenceIndex: 0
        )
        // 300 WPM => 0.2s per word => 3 words * 1.0 = 0.6s
        XCTAssertEqual(
            ReadingPacerMath.chunkDuration(for: normalChunk, targetWPM: 300, punctuationPausesEnabled: true),
            0.6,
            accuracy: 0.0001
        )

        let periodChunk = TextChunk(
            id: 1,
            text: "jumps over.",
            wordCount: 2,
            pauseMultiplier: 1.8,
            orpIndex: 1,
            blockID: "b1",
            sentenceIndex: 0
        )
        // 300 WPM => 0.2s * 2 * 1.8 = 0.72s
        XCTAssertEqual(
            ReadingPacerMath.chunkDuration(for: periodChunk, targetWPM: 300, punctuationPausesEnabled: true),
            0.72,
            accuracy: 0.0001
        )
        // Without punctuation pauses => 0.2s * 2 * 1.0 = 0.40s
        XCTAssertEqual(
            ReadingPacerMath.chunkDuration(for: periodChunk, targetWPM: 300, punctuationPausesEnabled: false),
            0.40,
            accuracy: 0.0001
        )

        let sentence1Chunk = TextChunk(
            id: 2,
            text: "Second sentence",
            wordCount: 2,
            pauseMultiplier: 1.0,
            orpIndex: 1,
            blockID: "b1",
            sentenceIndex: 1
        )
        let sentence1End = TextChunk(
            id: 3,
            text: "ends here.",
            wordCount: 2,
            pauseMultiplier: 1.8,
            orpIndex: 1,
            blockID: "b1",
            sentenceIndex: 1
        )
        let chunks = [normalChunk, periodChunk, sentence1Chunk, sentence1End]
        XCTAssertEqual(ReadingPacerMath.rewindOneSentenceIndex(from: 3, in: chunks), 0)
        XCTAssertEqual(ReadingPacerMath.rewindOneSentenceIndex(from: 0, in: chunks), 0)
    }

    func testElapsedTrackerExcludesPausedTimeFromRawWPM() {
        var tracker = ReadingElapsedTracker()
        tracker.start(at: .seconds(0))
        tracker.pause(at: .seconds(10))
        // Paused for 50 seconds
        tracker.resume(at: .seconds(60))
        let active = tracker.activeSeconds(at: .seconds(80))
        XCTAssertEqual(active, 30.0, accuracy: 0.001)

        // 150 words in 30 active seconds = 300 WPM
        let rawWPM = ReadingPacerMath.computeRawWPM(wordCount: 150, activeReadingSeconds: active)
        XCTAssertEqual(rawWPM, 300.0, accuracy: 0.001)
    }

    // MARK: - ComprehensionScorerTests

    func testEffectiveWPMAndOralRecallLemmatization() {
        XCTAssertEqual(ComprehensionScorer.effectiveWPM(rawWPM: 500, comprehensionScore: 0.5), 250, accuracy: 0.001)
        XCTAssertEqual(ComprehensionScorer.effectiveWPM(rawWPM: 320, comprehensionScore: 0.9), 288, accuracy: 0.001)
        XCTAssertEqual(ComprehensionScorer.effectiveWPM(rawWPM: 300, comprehensionScore: 1.5), 300, accuracy: 0.001)
        XCTAssertEqual(ComprehensionScorer.effectiveWPM(rawWPM: 300, comprehensionScore: -0.2), 0, accuracy: 0.001)

        let emptyEval = ComprehensionScorer.evaluateOralRecall(
            transcript: "   \n ",
            expectedConcepts: ["optimize", "latency"],
            selfAuditRatings: [.coreThesis: .miss, .keyEvidence: .miss, .nuanceConclusion: .miss]
        )
        XCTAssertEqual(emptyEval.conceptCoverageScore, 0.0, accuracy: 0.001)
        XCTAssertEqual(emptyEval.blendedScore, 0.0, accuracy: 0.001)

        let spokenEval = ComprehensionScorer.evaluateOralRecall(
            transcript: "By optimizing local pipelines, latencies drop significantly.",
            expectedConcepts: ["optimize", "latency", "quantized"],
            selfAuditRatings: [.coreThesis: .pass, .keyEvidence: .pass, .nuanceConclusion: .partial]
        )
        XCTAssertTrue(spokenEval.matchedConcepts.contains("optimize"))
        XCTAssertTrue(spokenEval.matchedConcepts.contains("latency"))
        XCTAssertEqual(spokenEval.conceptCoverageScore, 2.0 / 3.0, accuracy: 0.01)
        // rubric = (1 + 1 + 0.5) / 3 = 0.8333...; blended = 0.6*(2/3) + 0.4*(2.5/3) = 0.4 + 0.3333 = 0.7333
        XCTAssertEqual(spokenEval.blendedScore, 0.7333, accuracy: 0.01)
    }

    // MARK: - AdaptiveProgressionTests

    func testAdaptiveProgressionRulesAndClamps() {
        var profile = ReadingProfile(mode: .guidedPacer, currentTargetWPM: 300, consecutivePassStreak: 0, preferredChunkSize: 3)

        // First pass >= 80% increments streak to 1, holds WPM
        let first = ComprehensionScorer.applyAdaptiveProgression(profile: profile, rawWPM: 305, comprehensionScore: 0.85)
        XCTAssertEqual(first.updatedProfile.consecutivePassStreak, 1)
        XCTAssertEqual(first.updatedProfile.currentTargetWPM, 300)
        XCTAssertEqual(first.adjustment, .held(wpm: 300, streak: 1))

        // Second pass >= 90% bumps +20 and resets streak
        let second = ComprehensionScorer.applyAdaptiveProgression(profile: first.updatedProfile, rawWPM: 305, comprehensionScore: 0.92)
        XCTAssertEqual(second.updatedProfile.consecutivePassStreak, 0)
        XCTAssertEqual(second.updatedProfile.currentTargetWPM, 320)
        XCTAssertEqual(second.adjustment, .increased(newWPM: 320, delta: 20))

        // Second pass between 80% and 89% bumps +15
        profile = ReadingProfile(mode: .phraseRSVP, currentTargetWPM: 320, consecutivePassStreak: 1, preferredChunkSize: 3)
        let bump15 = ComprehensionScorer.applyAdaptiveProgression(profile: profile, rawWPM: 320, comprehensionScore: 0.82)
        XCTAssertEqual(bump15.updatedProfile.currentTargetWPM, 335)
        XCTAssertEqual(bump15.adjustment, .increased(newWPM: 335, delta: 15))

        // Score 60-79% holds and resets streak
        profile.consecutivePassStreak = 1
        let hold = ComprehensionScorer.applyAdaptiveProgression(profile: profile, rawWPM: 320, comprehensionScore: 0.70)
        XCTAssertEqual(hold.updatedProfile.currentTargetWPM, 320)
        XCTAssertEqual(hold.updatedProfile.consecutivePassStreak, 0)
        XCTAssertEqual(hold.adjustment, .held(wpm: 320, streak: 0))

        // Score < 60% drops -20 and suggests smaller chunk if > 2
        let drop = ComprehensionScorer.applyAdaptiveProgression(profile: profile, rawWPM: 320, comprehensionScore: 0.50)
        XCTAssertEqual(drop.updatedProfile.currentTargetWPM, 300)
        XCTAssertEqual(drop.adjustment, .decreased(newWPM: 300, delta: -20, suggestSmallerChunk: true))

        // Floor & Ceiling Clamps
        let floorProfile = ReadingProfile(mode: .guidedPacer, currentTargetWPM: 145, consecutivePassStreak: 0, preferredChunkSize: 2)
        let floored = ComprehensionScorer.applyAdaptiveProgression(profile: floorProfile, rawWPM: 140, comprehensionScore: 0.40)
        XCTAssertEqual(floored.updatedProfile.currentTargetWPM, 140)

        let ceilingProfile = ReadingProfile(mode: .phraseRSVP, currentTargetWPM: 845, consecutivePassStreak: 1, preferredChunkSize: 2)
        let capped = ComprehensionScorer.applyAdaptiveProgression(profile: ceilingProfile, rawWPM: 850, comprehensionScore: 0.95)
        XCTAssertEqual(capped.updatedProfile.currentTargetWPM, 850)
    }

    // MARK: - ReadingStoreTests

    func testStoreMigrationDeduplicationAndTrendAggregation() throws {
        let db = try DatabaseManager(path: nil)
        let store = ReadingStore(databaseManager: db)

        let doc = DocumentParser.parseText(
            "# Imported Article\n\nFast readers avoid regressions by chunking phrases smoothly.",
            title: "Imported Article",
            sourceKind: .markdown
        )
        let passage1 = ReadingChunker.makeImportedPassage(from: doc, source: .importedDocument)
        let passage2 = ReadingChunker.makeImportedPassage(from: doc, source: .importedDocument)
        XCTAssertEqual(passage1.id, passage2.id)

        try store.upsertPassage(passage1)
        try store.upsertPassage(passage2)
        let imported = try store.fetchImportedPassages()
        XCTAssertEqual(imported.count, 1)

        let t0 = Date(timeIntervalSince1970: 1_700_000_000)
        let t1 = t0.addingTimeInterval(3600)

        let first = try store.saveAttemptAndAdvanceProfile(
            passage: passage1,
            mode: .guidedPacer,
            targetWPM: 280,
            rawWPM: 285,
            comprehensionScore: 0.85,
            chunkSize: 3,
            readingDurationSec: 40,
            oralTranscript: "Readers avoid regressions by chunking.",
            matchedConcepts: ["regression", "chunk"],
            now: t0
        )
        XCTAssertEqual(first.profile.consecutivePassStreak, 1)
        XCTAssertEqual(first.attempt.effectiveWPM, 285 * 0.85, accuracy: 0.001)

        let second = try store.saveAttemptAndAdvanceProfile(
            passage: ReadingCatalog.all[0],
            mode: .guidedPacer,
            targetWPM: 280,
            rawWPM: 295,
            comprehensionScore: 0.92,
            chunkSize: 3,
            readingDurationSec: 45,
            now: t1
        )
        XCTAssertEqual(second.profile.currentTargetWPM, 300)
        XCTAssertEqual(second.profile.consecutivePassStreak, 0)

        let overview = try store.fetchOverview()
        XCTAssertEqual(overview.totalDrills, 2)
        XCTAssertEqual(overview.trendPoints.count, 2)
        XCTAssertEqual(overview.trendPoints.first?.index, 1)
        XCTAssertEqual(overview.trendPoints.last?.index, 2)
        XCTAssertGreaterThan(overview.bestEffectiveWPM, 240)
    }

    func testCatalogIntegrity() {
        XCTAssertEqual(ReadingCatalog.all.count, 8)
        XCTAssertEqual(Set(ReadingCatalog.all.map(\.id)).count, 8)
        for passage in ReadingCatalog.all {
            XCTAssertFalse(passage.questions.isEmpty)
            XCTAssertFalse(passage.expectedConcepts.isEmpty)
            for q in passage.questions {
                XCTAssertTrue(q.options.indices.contains(q.correctIndex))
            }
        }
    }
}
