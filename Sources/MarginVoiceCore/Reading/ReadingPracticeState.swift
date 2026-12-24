import Combine
import Foundation

public enum ReadingDrillStage: Equatable, Sendable {
    case reading
    case testing
    case results
}

public struct ReadingActiveSession: Sendable {
    public var passage: ReadingPassage
    public var chapter: PassageChapter
    public var mode: ReadingMode
    public var targetWPM: Int
    public var chunkSize: Int
    public var chunkingStrategy: ChunkingStrategy
    public var punctuationPausesEnabled: Bool
    public var stage: ReadingDrillStage
    public var blocks: [ReaderBlock]
    public var chunks: [TextChunk]
    public var readingDurationSeconds: Double
    public var rawWPM: Double

    // Testing state
    public var selectedMCQAnswers: [String: Int]
    public var oralTranscript: String
    public var selfAuditRatings: [SelfAuditCriterion: SelfAuditRating]
    public var includeOralRecallOnBuiltIn: Bool

    // Results state
    public var completedAttempt: ReadingAttempt?
    public var oralEvaluation: OralRecallEvaluation?
    public var adaptiveAdjustment: ReadingAdaptiveAdjustment?
    public var inspectedBlockKey: String?

    public init(
        passage: ReadingPassage,
        chapter: PassageChapter,
        mode: ReadingMode,
        targetWPM: Int,
        chunkSize: Int,
        chunkingStrategy: ChunkingStrategy = .semantic,
        punctuationPausesEnabled: Bool,
        blocks: [ReaderBlock],
        chunks: [TextChunk]
    ) {
        self.passage = passage
        self.chapter = chapter
        self.mode = mode
        self.targetWPM = targetWPM
        self.chunkSize = chunkSize
        self.chunkingStrategy = chunkingStrategy
        self.punctuationPausesEnabled = punctuationPausesEnabled
        self.stage = .reading
        self.blocks = blocks
        self.chunks = chunks
        self.readingDurationSeconds = 0
        self.rawWPM = 0
        self.selectedMCQAnswers = [:]
        self.oralTranscript = ""
        self.selfAuditRatings = [
            .coreThesis: .partial,
            .keyEvidence: .partial,
            .nuanceConclusion: .partial
        ]
        self.includeOralRecallOnBuiltIn = false
        self.completedAttempt = nil
        self.oralEvaluation = nil
        self.adaptiveAdjustment = nil
        self.inspectedBlockKey = nil
    }
}

@MainActor
public final class ReadingPracticeState: ObservableObject {
    public let readingStore: ReadingStore
    public let pacerEngine = ReadingPacerEngine()
    private let audioRecorder: AudioRecorder
    private let transcriber: any VoiceTranscribing
    private let modelNameProvider: () -> String
    private let anchorResolver = AnchorResolver()
    private var chaptersByPassageID: [String: (passage: ReadingPassage, chapters: [PassageChapter])] = [:]

    @Published public var overview: ReadingOverview
    @Published public var selectedMode: ReadingMode = .guidedPacer {
        didSet {
            syncSettingsFromProfile(for: selectedMode)
        }
    }
    @Published public var targetWPM: Int = ReadingMode.guidedPacer.defaultTargetWPM
    @Published public var chunkSize: Int = ReadingMode.guidedPacer.defaultChunkSize
    @Published public var chunkingStrategy: ChunkingStrategy = .semantic
    @Published public var punctuationPausesEnabled: Bool = true
    @Published public var searchText: String = ""
    @Published public var difficultyFilter: Int? = nil

    @Published public var activeSession: ReadingActiveSession?

    // Oral recall recording state
    @Published public var isRecording: Bool = false
    @Published public var isTranscribing: Bool = false
    @Published public var recordingElapsed: TimeInterval = 0
    @Published public var currentAudioLevel: Float = 0
    @Published public var waveformLevels: [Float] = Array(repeating: 0, count: 22)

    @Published public var errorMessage: String?
    @Published public var statusMessage: String?

    private var recordingTimer: Timer?
    private var recordingStartedAt: Date?

    public init(
        databaseManager: DatabaseManager,
        audioRecorder: AudioRecorder = AudioRecorder(),
        transcriber: any VoiceTranscribing,
        modelNameProvider: @escaping () -> String = { WhisperTranscriber.defaultModelName }
    ) {
        self.readingStore = ReadingStore(databaseManager: databaseManager)
        self.audioRecorder = audioRecorder
        self.transcriber = transcriber
        self.modelNameProvider = modelNameProvider

        let initialOverview = (try? readingStore.fetchOverview()) ?? ReadingOverview(
            profilesByMode: Dictionary(uniqueKeysWithValues: ReadingMode.allCases.map { ($0, ReadingProfile(mode: $0)) }),
            recentAttempts: [],
            importedPassages: [],
            bestEffectiveWPM: 0,
            averageComprehension: 0,
            totalDrills: 0,
            trendPoints: []
        )
        self.overview = initialOverview
        if let profile = initialOverview.profilesByMode[.guidedPacer] {
            self.targetWPM = profile.currentTargetWPM
            self.chunkSize = profile.preferredChunkSize
        }
    }

    public var allPassages: [ReadingPassage] {
        overview.importedPassages + ReadingCatalog.all
    }

    public var filteredPassages: [ReadingPassage] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return allPassages.filter { passage in
            if let diff = difficultyFilter, passage.difficulty != diff {
                return false
            }
            if query.isEmpty {
                return true
            }
            return passage.title.lowercased().contains(query)
                || passage.category.lowercased().contains(query)
                || passage.expectedConcepts.contains(where: { $0.lowercased().contains(query) })
        }
    }

    public func refresh() {
        do {
            overview = try readingStore.fetchOverview()
            syncSettingsFromProfile(for: selectedMode)
        } catch {
            errorMessage = "Could not load reading training data: \(error.localizedDescription)"
        }
    }

    public func syncSettingsFromProfile(for mode: ReadingMode) {
        if let profile = overview.profilesByMode[mode] {
            targetWPM = profile.currentTargetWPM
            chunkSize = mode.locksSingleWord ? 1 : profile.preferredChunkSize
        } else {
            targetWPM = mode.defaultTargetWPM
            chunkSize = mode.defaultChunkSize
        }
    }

    public func chapters(for passage: ReadingPassage) -> [PassageChapter] {
        if let cached = chaptersByPassageID[passage.id], cached.passage == passage {
            return cached.chapters
        }
        let chapters = ReadingChunker.splitIntoChaptersIfLong(passage, targetWords: 400)
        chaptersByPassageID[passage.id] = (passage, chapters)
        return chapters
    }

    // MARK: - Import

    @discardableResult
    public func importFile(at url: URL) -> ReadingPassage? {
        do {
            let parsed = try DocumentParser.parseFile(at: url)
            let passage = ReadingChunker.makeImportedPassage(from: parsed, source: .importedDocument)
            try readingStore.upsertPassage(passage)
            refresh()
            statusMessage = "Imported \"\(passage.title)\" (\(passage.wordCount) words)"
            return passage
        } catch {
            errorMessage = "Could not import document: \(error.localizedDescription)"
            return nil
        }
    }

    @discardableResult
    public func importPastedText(_ rawText: String, title: String? = nil) -> ReadingPassage? {
        let trimmed = rawText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            errorMessage = "Paste some text before importing."
            return nil
        }
        let parsed = DocumentParser.parseText(
            trimmed,
            title: title?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false ? title : nil,
            sourceKind: .markdown
        )
        let passage = ReadingChunker.makeImportedPassage(from: parsed, source: .clipboard)
        do {
            try readingStore.upsertPassage(passage)
            refresh()
            statusMessage = "Added \"\(passage.title)\" (\(passage.wordCount) words)"
            return passage
        } catch {
            errorMessage = "Could not save pasted passage: \(error.localizedDescription)"
            return nil
        }
    }

    public func deleteImportedPassage(_ passage: ReadingPassage) {
        guard passage.source != .builtIn else { return }
        do {
            try readingStore.deletePassage(id: passage.id)
            chaptersByPassageID.removeValue(forKey: passage.id)
            refresh()
        } catch {
            errorMessage = "Could not remove passage: \(error.localizedDescription)"
        }
    }

    public func deleteAttempt(_ attempt: ReadingAttempt) {
        do {
            try readingStore.deleteAttempt(id: attempt.id)
            refresh()
        } catch {
            errorMessage = "Could not delete reading attempt: \(error.localizedDescription)"
        }
    }

    // MARK: - Drill Lifecycle

    public func startDrill(passage: ReadingPassage, chapterIndex: Int = 0) {
        let chapters = chapters(for: passage)
        let safeIdx = chapters.indices.contains(chapterIndex) ? chapterIndex : 0
        let chapter = chapters[safeIdx]

        let parsed = DocumentParser.parseText(
            chapter.bodyMarkdown,
            title: chapter.title,
            sourceKind: .markdown
        )
        let effectiveChunkSize = selectedMode.locksSingleWord ? 1 : max(1, min(4, chunkSize))
        let effectiveStrategy: ChunkingStrategy = selectedMode.locksSingleWord ? .fixed : chunkingStrategy
        let chunks = ReadingChunker.chunk(
            document: parsed,
            chunkSize: effectiveChunkSize,
            strategy: effectiveStrategy,
            collapseCodeBlocks: true
        )

        guard !chunks.isEmpty else {
            errorMessage = "This passage does not contain readable text."
            return
        }

        let session = ReadingActiveSession(
            passage: passage,
            chapter: chapter,
            mode: selectedMode,
            targetWPM: ReadingPacerMath.clampedWPM(targetWPM),
            chunkSize: effectiveChunkSize,
            chunkingStrategy: effectiveStrategy,
            punctuationPausesEnabled: punctuationPausesEnabled,
            blocks: parsed.blocks,
            chunks: chunks
        )
        activeSession = session

        pacerEngine.configure(
            chunks: chunks,
            totalWords: chapter.wordCount,
            mode: selectedMode,
            targetWPM: session.targetWPM,
            punctuationPausesEnabled: punctuationPausesEnabled
        ) { [weak self] in
            self?.finishReadingPhase()
        }
        pacerEngine.start()
    }

    public func finishReadingPhase() {
        guard var session = activeSession, session.stage == .reading else { return }
        if !pacerEngine.isFinished {
            pacerEngine.stop()
        }
        let elapsed = max(0.5, pacerEngine.activeReadingSeconds)
        let rawWPM = ReadingPacerMath.computeRawWPM(
            wordCount: session.chapter.wordCount,
            activeReadingSeconds: elapsed
        )
        session.readingDurationSeconds = elapsed
        session.rawWPM = rawWPM
        session.targetWPM = pacerEngine.targetWPM
        session.stage = .testing
        activeSession = session
    }

    public func closeActiveDrill() {
        stopOralRecallRecordingIfNeeded()
        pacerEngine.stop()
        activeSession = nil
    }

    // MARK: - Comprehension Testing & Oral Recall

    public func selectMCQOption(questionId: String, optionIndex: Int) {
        guard var session = activeSession, session.stage == .testing else { return }
        session.selectedMCQAnswers[questionId] = optionIndex
        activeSession = session
    }

    public func setSelfAuditRating(_ rating: SelfAuditRating, for criterion: SelfAuditCriterion) {
        guard var session = activeSession else { return }
        session.selfAuditRatings[criterion] = rating
        activeSession = session
    }

    public func toggleBuiltInOralRecall() {
        guard var session = activeSession else { return }
        session.includeOralRecallOnBuiltIn.toggle()
        activeSession = session
    }

    public func startOralRecallRecording() {
        guard !isRecording, !isTranscribing, activeSession?.stage == .testing else { return }

        Task { @MainActor [weak self] in
            guard let self else { return }
            let granted = await AudioRecorder.requestMicrophonePermission()
            guard granted else {
                self.errorMessage = AudioRecorderError.permissionDenied.localizedDescription
                return
            }

            do {
                self.recordingElapsed = 0
                self.recordingStartedAt = Date()
                self.isRecording = true

                try self.audioRecorder.startRecording { [weak self] level in
                    Task { @MainActor [weak self] in
                        guard let self, self.isRecording else { return }
                        self.currentAudioLevel = level
                        var next = self.waveformLevels
                        if !next.isEmpty { next.removeFirst() }
                        next.append(level)
                        self.waveformLevels = next
                    }
                }

                self.recordingTimer?.invalidate()
                self.recordingTimer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
                    Task { @MainActor [weak self] in
                        guard let self, let started = self.recordingStartedAt, self.isRecording else { return }
                        let elapsed = Date().timeIntervalSince(started)
                        self.recordingElapsed = elapsed
                        if elapsed >= 45.0 {
                            self.stopOralRecallRecording()
                        }
                    }
                }
            } catch {
                self.recordingTimer?.invalidate()
                self.recordingTimer = nil
                self.recordingStartedAt = nil
                self.isRecording = false
                self.errorMessage = "Could not start recording: \(error.localizedDescription)"
            }
        }
    }

    public func stopOralRecallRecording() {
        guard isRecording else { return }
        recordingTimer?.invalidate()
        recordingTimer = nil
        isRecording = false
        currentAudioLevel = 0
        waveformLevels = Array(repeating: 0, count: 22)

        do {
            let recorded = try audioRecorder.stopRecording(saveClip: false, clipsDirectory: nil)
            if let url = recorded.audioFileURL {
                try? FileManager.default.removeItem(at: url)
            }
            guard activeSession?.stage == .testing else { return }

            isTranscribing = true
            let modelName = modelNameProvider()

            Task { [weak self] in
                guard let self else { return }
                do {
                    let result = try await self.transcriber.transcribe(
                        samples: recorded.samples,
                        modelName: modelName
                    )
                    if var session = self.activeSession {
                        session.oralTranscript = result.text
                        if !session.passage.questions.isEmpty {
                            session.includeOralRecallOnBuiltIn = true
                        }
                        self.activeSession = session
                    }
                } catch {
                    if !(error is CancellationError) {
                        self.errorMessage = error.localizedDescription
                    }
                }
                self.isTranscribing = false
            }
        } catch {
            isTranscribing = false
            errorMessage = "Could not finish recording: \(error.localizedDescription)"
        }
    }

    private func stopOralRecallRecordingIfNeeded() {
        if isRecording {
            recordingTimer?.invalidate()
            recordingTimer = nil
            isRecording = false
            currentAudioLevel = 0
            waveformLevels = Array(repeating: 0, count: 22)
            _ = try? audioRecorder.stopRecording(saveClip: false, clipsDirectory: nil)
        }
    }

    public func submitTestAndFinish() {
        guard var session = activeSession, session.stage == .testing else { return }

        let hasQuestions = !session.passage.questions.isEmpty
        if hasQuestions && session.selectedMCQAnswers.count < session.passage.questions.count {
            errorMessage = "Answer all \(session.passage.questions.count) quick comprehension questions before continuing."
            return
        }

        let concepts = session.chapter.expectedConcepts.isEmpty
            ? session.passage.expectedConcepts
            : session.chapter.expectedConcepts

        let oralTranscriptTrimmed = session.oralTranscript.trimmingCharacters(in: .whitespacesAndNewlines)
        let shouldEvaluateOral = !hasQuestions || session.includeOralRecallOnBuiltIn || !oralTranscriptTrimmed.isEmpty

        let oralEval: OralRecallEvaluation? = shouldEvaluateOral
            ? ComprehensionScorer.evaluateOralRecall(
                transcript: oralTranscriptTrimmed,
                expectedConcepts: concepts,
                selfAuditRatings: session.selfAuditRatings
            )
            : nil

        let finalScore: Double
        if hasQuestions {
            let mcq = ComprehensionScorer.scoreMCQs(
                questions: session.passage.questions,
                selectedIndices: session.selectedMCQAnswers
            )
            finalScore = ComprehensionScorer.combineBuiltInScores(
                mcqScore: mcq.score,
                oralEvaluation: oralEval
            )
        } else {
            finalScore = oralEval?.blendedScore ?? 0.0
        }

        do {
            let result = try readingStore.saveAttemptAndAdvanceProfile(
                passage: session.passage,
                mode: session.mode,
                targetWPM: session.targetWPM,
                rawWPM: session.rawWPM,
                comprehensionScore: finalScore,
                chunkSize: session.chunkSize,
                readingDurationSec: session.readingDurationSeconds,
                oralTranscript: oralTranscriptTrimmed.isEmpty ? nil : oralTranscriptTrimmed,
                matchedConcepts: oralEval?.matchedConcepts ?? []
            )

            session.completedAttempt = result.attempt
            session.oralEvaluation = oralEval
            session.adaptiveAdjustment = result.adjustment
            session.stage = .results
            activeSession = session

            refresh()
            statusMessage = result.adjustment.badgeText
        } catch {
            errorMessage = "Could not save reading attempt: \(error.localizedDescription)"
        }
    }

    public func resolveBlockForConcept(_ concept: String) -> ReaderBlock? {
        guard let session = activeSession else { return nil }
        let matched = session.blocks.first {
            $0.kind != .code && $0.text.localizedCaseInsensitiveContains(concept)
        }
        return anchorResolver.resolveActiveBlock(
            blocks: session.blocks,
            selectedBlockKey: matched?.stableKey,
            visibleBlockKeys: []
        )
    }

    public func inspectConcept(_ concept: String) {
        guard var session = activeSession else { return }
        session.inspectedBlockKey = resolveBlockForConcept(concept)?.stableKey
        activeSession = session
    }

    public func inspectBlockKey(_ key: String?) {
        guard var session = activeSession else { return }
        session.inspectedBlockKey = key
        activeSession = session
    }
}
