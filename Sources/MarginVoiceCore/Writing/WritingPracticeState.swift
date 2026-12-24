import AVFoundation
import Combine
import Foundation

public enum WritingBiteStage: Int, CaseIterable, Sendable {
    case learn = 0
    case drill = 1
    case audit = 2

    public var title: String {
        switch self {
        case .learn: return "Model"
        case .drill: return "Drill"
        case .audit: return "Audit"
        }
    }
}

public struct WritingActiveBite: Sendable {
    public var bite: WritingBite
    public var drill: WritingDrill
    public var stage: WritingBiteStage
    public var inputMode: WritingInputMode
    public var showStarterCue: Bool
    public var showExampleInDrill: Bool
    public var draftText: String
    public var transcript: String
    public var audioFilename: String?
    public var durationSeconds: Double
    public var rubricResults: [String: Bool]
    public var reflectionNote: String

    public init(
        bite: WritingBite,
        drill: WritingDrill,
        stage: WritingBiteStage = .learn,
        inputMode: WritingInputMode = .text,
        showStarterCue: Bool = true,
        showExampleInDrill: Bool = false,
        draftText: String = "",
        transcript: String = "",
        audioFilename: String? = nil,
        durationSeconds: Double = 0,
        rubricResults: [String: Bool] = [:],
        reflectionNote: String = ""
    ) {
        self.bite = bite
        self.drill = drill
        self.stage = stage
        self.inputMode = inputMode
        self.showStarterCue = showStarterCue
        self.showExampleInDrill = showExampleInDrill
        self.draftText = draftText
        self.transcript = transcript
        self.audioFilename = audioFilename
        self.durationSeconds = durationSeconds
        self.rubricResults = rubricResults
        self.reflectionNote = reflectionNote
    }

    public var currentRubricScore: Double {
        WritingScheduler.rubricScore(results: rubricResults, criteria: bite.rubricCriteria)
    }
}

@MainActor
public final class WritingPracticeState: NSObject, ObservableObject, AVAudioPlayerDelegate {
    private static let keepAudioDefaultsKey = "marginvoice.writing.keepPracticeAudio.v1"

    public let writingStore: WritingStore
    private let audioRecorder: AudioRecorder
    private let transcriber: any VoiceTranscribing
    private let modelNameProvider: () -> String

    @Published public var overview: WritingPracticeOverview
    @Published public var activeBite: WritingActiveBite?
    @Published public var selectedPillarFilter: WritingPillar?
    @Published public var searchText: String = ""

    // Recording & Transcription
    @Published public var isRecording: Bool = false
    @Published public var isTranscribing: Bool = false
    @Published public var recordingElapsed: TimeInterval = 0
    @Published public var currentAudioLevel: Float = 0
    @Published public var waveformLevels: [Float] = Array(repeating: 0, count: 22)
    @Published public var playingAttemptId: String?
    @Published public var keepPracticeAudio: Bool {
        didSet {
            UserDefaults.standard.set(keepPracticeAudio, forKey: Self.keepAudioDefaultsKey)
        }
    }

    // Feedback
    @Published public var errorMessage: String?
    @Published public var statusMessage: String?

    private var recordingTimer: Timer?
    private var recordingStartedAt: Date?
    private var audioPlayer: AVAudioPlayer?

    public init(
        databaseManager: DatabaseManager,
        audioRecorder: AudioRecorder = AudioRecorder(),
        transcriber: any VoiceTranscribing,
        modelNameProvider: @escaping () -> String = { WhisperTranscriber.defaultModelName }
    ) {
        self.writingStore = WritingStore(databaseManager: databaseManager)
        self.audioRecorder = audioRecorder
        self.transcriber = transcriber
        self.modelNameProvider = modelNameProvider
        self.keepPracticeAudio = UserDefaults.standard.bool(forKey: Self.keepAudioDefaultsKey)
        self.overview = (try? writingStore.fetchOverview()) ?? WritingPracticeOverview(
            totalBites: WritingCatalog.all.count,
            sharpCount: 0,
            dueCount: 0,
            totalAttempts: 0,
            averageRubricScore: 0,
            upNext: WritingScheduler.prioritizedQueue(catalog: WritingCatalog.all, masteryByBiteId: [:]).first,
            masteryByBiteId: [:],
            recentAttempts: [],
            trendPoints: []
        )
        super.init()
    }

    public var filteredBites: [WritingBite] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return WritingCatalog.all.filter { bite in
            if let pillar = selectedPillarFilter, bite.pillar != pillar {
                return false
            }
            if query.isEmpty {
                return true
            }
            return bite.title.lowercased().contains(query)
                || bite.mentalModel.lowercased().contains(query)
                || bite.whenToUse.lowercased().contains(query)
                || bite.pillar.displayName.lowercased().contains(query)
        }
    }

    public func refresh() {
        do {
            overview = try writingStore.fetchOverview()
        } catch {
            errorMessage = "Could not load writing practice data: \(error.localizedDescription)"
        }
    }

    public func startUpNextBite() {
        if let upNext = overview.upNext {
            startBite(upNext.bite, drill: upNext.recommendedDrill)
        } else if let first = WritingCatalog.all.first {
            startBite(first)
        }
    }

    public func startBite(
        _ bite: WritingBite,
        drill: WritingDrill? = nil,
        startAt stage: WritingBiteStage = .learn,
        inputMode: WritingInputMode = .text
    ) {
        cancelActiveRecordingIfNeeded()
        stopPlayback()

        let mastery = overview.masteryByBiteId[bite.id]
        let isFirstAttempt = (mastery?.attemptsCount ?? 0) == 0
        let lastDrillId = overview.recentAttempts.first(where: { $0.biteId == bite.id })?.drillId
        let chosenDrill = drill ?? WritingScheduler.recommendedDrill(for: bite, lastDrillId: lastDrillId)

        activeBite = WritingActiveBite(
            bite: bite,
            drill: chosenDrill,
            stage: stage,
            inputMode: inputMode,
            showStarterCue: isFirstAttempt,
            showExampleInDrill: false
        )
    }

    public func closeActiveBite() {
        cancelActiveRecordingIfNeeded()
        stopPlayback()
        removeTemporaryAudioIfUnsaved()
        activeBite = nil
    }

    public func selectDrill(_ drill: WritingDrill) {
        guard var current = activeBite else { return }
        current.drill = drill
        activeBite = current
    }

    public func cycleNextDrill() {
        guard let current = activeBite, current.bite.drills.count > 1 else { return }
        let drills = current.bite.drills
        let idx = drills.firstIndex(where: { $0.id == current.drill.id }) ?? 0
        let next = drills[(idx + 1) % drills.count]
        selectDrill(next)
    }

    public func advanceToDrill(inputMode: WritingInputMode? = nil) {
        guard var current = activeBite else { return }
        current.stage = .drill
        if let inputMode {
            current.inputMode = inputMode
        }
        current.showExampleInDrill = false
        activeBite = current
    }

    public func returnToModel() {
        guard !isRecording, !isTranscribing else { return }
        guard var current = activeBite else { return }
        current.stage = .learn
        activeBite = current
    }

    public func toggleInputMode() {
        guard !isRecording, !isTranscribing else { return }
        guard var current = activeBite else { return }
        current.inputMode = current.inputMode == .voice ? .text : .voice
        activeBite = current
    }

    public func retryDrill() {
        guard !isRecording, !isTranscribing else { return }
        guard var current = activeBite else { return }
        removeTemporaryAudioIfUnsaved()
        current.stage = .drill
        current.transcript = ""
        current.draftText = ""
        current.audioFilename = nil
        current.durationSeconds = 0
        current.rubricResults = [:]
        current.reflectionNote = ""
        recordingElapsed = 0
        activeBite = current
    }

    // MARK: - Voice Drill Capture

    public func toggleVoiceRecording() {
        if isRecording {
            stopVoiceRecording()
        } else {
            startVoiceRecording()
        }
    }

    public func startVoiceRecording() {
        guard !isRecording, !isTranscribing, activeBite != nil else { return }
        stopPlayback()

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
                        if let target = self.activeBite?.drill.targetSeconds,
                           elapsed >= TimeInterval(target) {
                            self.stopVoiceRecording()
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

    public func stopVoiceRecording() {
        guard isRecording else { return }
        recordingTimer?.invalidate()
        recordingTimer = nil
        isRecording = false
        currentAudioLevel = 0
        waveformLevels = Array(repeating: 0, count: 22)

        do {
            let clipsDir = keepPracticeAudio ? (try? DatabaseManager.practiceAudioDirectoryURL()) : nil
            let recorded = try audioRecorder.stopRecording(
                saveClip: keepPracticeAudio && clipsDir != nil,
                clipsDirectory: clipsDir
            )
            guard activeBite != nil else {
                if let url = recorded.audioFileURL {
                    try? FileManager.default.removeItem(at: url)
                }
                return
            }

            isTranscribing = true
            let modelName = modelNameProvider()

            Task { [weak self] in
                guard let self else { return }
                do {
                    let result = try await self.transcriber.transcribe(
                        samples: recorded.samples,
                        modelName: modelName
                    )
                    if var current = self.activeBite {
                        self.removeTemporaryAudioIfUnsaved()
                        current.transcript = result.text
                        current.durationSeconds = recorded.durationSeconds
                        current.audioFilename = recorded.audioFileURL?.lastPathComponent
                        current.inputMode = .voice
                        current.stage = .audit
                        self.activeBite = current
                    }
                } catch {
                    if let url = recorded.audioFileURL {
                        try? FileManager.default.removeItem(at: url)
                    }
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

    // MARK: - Quick-Text Drill Capture

    public func submitTextDrill(elapsedSeconds: Double = 0) {
        guard var current = activeBite else { return }
        let trimmed = current.draftText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            errorMessage = "Write a brief response before moving to the self-audit."
            return
        }
        current.transcript = trimmed
        current.inputMode = .text
        current.audioFilename = nil
        current.durationSeconds = max(1, elapsedSeconds)
        current.stage = .audit
        activeBite = current
    }

    // MARK: - Audit & Spaced Readiness

    public func toggleRubricItem(id: String) {
        guard var current = activeBite else { return }
        let existing = current.rubricResults[id] ?? false
        current.rubricResults[id] = !existing
        activeBite = current
    }

    public func setRubricItem(id: String, passed: Bool) {
        guard var current = activeBite else { return }
        current.rubricResults[id] = passed
        activeBite = current
    }

    @discardableResult
    public func completeAudit(confidence: WritingConfidence) -> WritingAttempt? {
        guard let current = activeBite else { return nil }
        do {
            let (attempt, mastery) = try writingStore.saveAttempt(
                bite: current.bite,
                drill: current.drill,
                inputMode: current.inputMode,
                transcript: current.transcript,
                audioFilename: keepPracticeAudio ? current.audioFilename : nil,
                durationSeconds: current.durationSeconds,
                rubricResults: current.rubricResults,
                confidence: confidence,
                reflectionNote: current.reflectionNote
            )

            if keepPracticeAudio, let dir = try? DatabaseManager.practiceAudioDirectoryURL() {
                try? writingStore.prunePracticeAudioFiles(in: dir, keepLatestCount: 10)
            }

            activeBite = nil
            refresh()

            let intervalDays = WritingScheduler.intervalDays(forBox: mastery.leitnerBox)
            statusMessage = "\(current.bite.title) saved · Next review in \(intervalDays)d"
            return attempt
        } catch {
            errorMessage = "Could not save practice attempt: \(error.localizedDescription)"
            return nil
        }
    }

    public func deleteAttempt(_ attempt: WritingAttempt) {
        if playingAttemptId == attempt.id {
            stopPlayback()
        }
        if let filename = attempt.audioFilename,
           let dir = try? DatabaseManager.practiceAudioDirectoryURL() {
            try? FileManager.default.removeItem(at: dir.appendingPathComponent(filename))
        }
        do {
            try writingStore.deleteAttempt(id: attempt.id)
            refresh()
        } catch {
            errorMessage = "Could not delete attempt: \(error.localizedDescription)"
        }
    }

    public func markdown(for attempt: WritingAttempt) -> String {
        let bite = WritingCatalog.bite(withId: attempt.biteId)
        let drill = bite?.drills.first { $0.id == attempt.drillId }
        return WritingMarkdownExporter.export(attempt: attempt, bite: bite, drill: drill)
    }

    public func activeBiteDraftMarkdown() -> String? {
        guard let current = activeBite else { return nil }
        let draftAttempt = WritingAttempt(
            biteId: current.bite.id,
            drillId: current.drill.id,
            inputMode: current.inputMode,
            transcript: current.transcript,
            audioFilename: current.audioFilename,
            durationSeconds: current.durationSeconds,
            rubricResultsJson: WritingAttempt.encodeRubricResults(current.rubricResults),
            rubricScore: current.currentRubricScore,
            confidence: .gotIt,
            reflectionNote: current.reflectionNote.isEmpty ? nil : current.reflectionNote
        )
        return WritingMarkdownExporter.export(attempt: draftAttempt, bite: current.bite, drill: current.drill)
    }

    // MARK: - Playback

    public func togglePlayback(for attempt: WritingAttempt) {
        if playingAttemptId == attempt.id {
            stopPlayback()
            return
        }
        guard let filename = attempt.audioFilename,
              let dir = try? DatabaseManager.practiceAudioDirectoryURL() else {
            return
        }
        let url = dir.appendingPathComponent(filename)
        guard FileManager.default.fileExists(atPath: url.path) else {
            errorMessage = "Audio clip for this drill is no longer on disk."
            return
        }

        stopPlayback()
        do {
            try AudioRecorder.configureAudioSessionForPlayback()
            let player = try AVAudioPlayer(contentsOf: url)
            player.delegate = self
            player.prepareToPlay()
            player.play()
            audioPlayer = player
            playingAttemptId = attempt.id
        } catch {
            errorMessage = "Could not play audio clip: \(error.localizedDescription)"
        }
    }

    public func stopPlayback() {
        audioPlayer?.stop()
        audioPlayer = nil
        playingAttemptId = nil
    }

    nonisolated public func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor [weak self] in
            self?.playingAttemptId = nil
            self?.audioPlayer = nil
        }
    }

    // MARK: - Helpers

    private func cancelActiveRecordingIfNeeded() {
        guard isRecording else { return }
        recordingTimer?.invalidate()
        recordingTimer = nil
        isRecording = false
        currentAudioLevel = 0
        waveformLevels = Array(repeating: 0, count: 22)
        if let recorded = try? audioRecorder.stopRecording(saveClip: false),
           let url = recorded.audioFileURL {
            try? FileManager.default.removeItem(at: url)
        }
    }

    private func removeTemporaryAudioIfUnsaved() {
        guard let filename = activeBite?.audioFilename,
              let dir = try? DatabaseManager.practiceAudioDirectoryURL() else {
            return
        }
        try? FileManager.default.removeItem(at: dir.appendingPathComponent(filename))
    }
}
