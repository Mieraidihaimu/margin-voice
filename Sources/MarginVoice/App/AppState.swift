import AVFoundation
import Foundation
import MarginVoiceCore
import SwiftUI
import UniformTypeIdentifiers

public enum MacNavigationDestination: Hashable {
    case frameworks
    case writing
    case reading
    case history
    case session(String)
}

@MainActor
public final class AppState: NSObject, ObservableObject, AVAudioPlayerDelegate {
    // MARK: - Services
    public let databaseManager: DatabaseManager
    public let sessionStore: SessionStore
    private let audioRecorder = AudioRecorder()
    private let hotkeyMonitor = HotkeyMonitor()
    private let transcriber = WhisperTranscriber()
    public lazy var writingState: WritingPracticeState = WritingPracticeState(
        databaseManager: databaseManager,
        audioRecorder: audioRecorder,
        transcriber: transcriber,
        modelNameProvider: { [weak self] in
            self?.selectedModelName ?? WhisperTranscriber.defaultModelName
        }
    )
    public lazy var readingState: ReadingPracticeState = ReadingPracticeState(
        databaseManager: databaseManager,
        audioRecorder: audioRecorder,
        transcriber: transcriber,
        modelNameProvider: { [weak self] in
            self?.selectedModelName ?? WhisperTranscriber.defaultModelName
        }
    )
    private lazy var hudController = FloatingHUDController(appState: self)

    // MARK: - Navigation & Library
    @Published public var destination: MacNavigationDestination = .frameworks
    @Published public var frameworks: [ThinkingFramework] = FrameworkCatalog.all
    @Published public var timelineSummaries: [SessionTimelineSummary] = []
    @Published public var activeDetail: SessionDetail?
    @Published public var selectedQuestionByStepId: [String: String] = [:]
    @Published public var expandedStepIds: Set<String> = []
    @Published public var collapsedStepIds: Set<String> = []
    @Published public var expandedPromptStepIds: Set<String> = []
    @Published public var composingTextStepId: String?
    @Published public var historyCategoryFilter: FrameworkCategory?
    @Published public var historyHighReliefOnly: Bool = false
    @Published public var journalFilter: JournalEntryFilter = .all
    @Published public var frameworkSearchText: String = ""
    @Published public var frameworkFilter: FrameworkPickerFilter = .all
    @Published public var pinnedFrameworkIds: [String] = PinnedFrameworkStore.loadPinnedIds()
    @Published public var frameworkUsageStats: [String: FrameworkUsageStats] = [:]
    @Published public var resumeCandidate: ResumeSessionCandidate?
    @Published public var dismissedResumeSessionIds: Set<String> = []
    @Published public var inspectedFramework: ThinkingFramework? = FrameworkCatalog.all.first
    @Published public var isFrameworkInspectorPresented: Bool = false

    // MARK: - Check-In Sheets
    @Published public var isCompletionCheckInPresented: Bool = false

    // MARK: - Recording & WhisperKit
    @Published public var isRecording: Bool = false
    @Published public var isTranscribing: Bool = false
    @Published public var currentAudioLevel: Float = 0.08
    @Published public var waveformLevels: [Float] = Array(repeating: 0.08, count: 24)
    @Published public var recordingDuration: TimeInterval = 0
    @Published public var whisperState: WhisperPipelineState = .idle
    @Published public var selectedModelName: String = WhisperTranscriber.defaultModelName
    @Published public var saveAudioClips: Bool = true
    @Published public var registeredHotkeys: [HotkeyBinding] = []

    // MARK: - UI & Playback
    @Published public var statusBanner: String?
    @Published public var errorMessage: String?
    @Published public var playingTakeId: String?

    private var recordingTimer: Timer?
    private var recordingStartedAt: Date?
    private var recordingSessionId: String?
    private var recordingStep: FrameworkStepTemplate?
    private var recordingPromptQuestion: String?
    private var recordingActivity: NSObjectProtocol?
    private var audioPlayer: AVAudioPlayer?

    public var currentStep: FrameworkStepTemplate? {
        guard let detail = activeDetail else { return nil }
        let idx = min(max(0, detail.session.currentStepIndex), max(0, detail.framework.steps.count - 1))
        return detail.framework.steps.indices.contains(idx) ? detail.framework.steps[idx] : nil
    }

    public var filteredFrameworks: [ThinkingFramework] {
        FrameworkCatalog.filtered(
            filter: frameworkFilter,
            query: frameworkSearchText,
            pinnedIds: pinnedFrameworkIds,
            usageStats: frameworkUsageStats
        )
    }

    public var quickAccessFrameworks: [ThinkingFramework] {
        PinnedFrameworkStore.quickAccessFrameworks(
            from: frameworks,
            pinnedIds: pinnedFrameworkIds,
            usageStats: frameworkUsageStats
        )
    }

    public func isPinned(_ frameworkId: String) -> Bool {
        pinnedFrameworkIds.contains(frameworkId)
    }

    public func togglePin(frameworkId: String) {
        pinnedFrameworkIds = PinnedFrameworkStore.togglePin(frameworkId: frameworkId)
    }

    public func dismissResumeCandidate() {
        if let id = resumeCandidate?.id {
            dismissedResumeSessionIds.insert(id)
        }
        resumeCandidate = nil
    }

    public var filteredTimelineSummaries: [SessionTimelineSummary] {
        timelineSummaries.filter { summary in
            if let cat = historyCategoryFilter, summary.session.category != cat {
                return false
            }
            if historyHighReliefOnly {
                guard let delta = summary.session.intensityDelta,
                      summary.session.category.checkInStyle.isSignificantShift(delta: delta) else {
                    return false
                }
            }
            return true
        }
    }

    public var journalEntries: [JournalEntry] {
        JournalFeed.build(
            sessions: timelineSummaries,
            writingAttempts: writingState.overview.recentAttempts,
            readingAttempts: readingState.overview.recentAttempts,
            readingPassages: readingState.allPassages,
            filter: journalFilter,
            decompressCategory: (journalFilter == .all || journalFilter == .decompress) ? historyCategoryFilter : nil,
            highShiftOnly: (journalFilter == .all || journalFilter == .decompress) ? historyHighReliefOnly : false
        )
    }

    public var journalInsights: JournalInsightsSummary {
        JournalFeed.summarize(
            sessions: filteredTimelineSummaries,
            writingAttempts: writingState.overview.recentAttempts,
            readingAttempts: readingState.overview.recentAttempts
        )
    }

    public override init() {
        do {
            let dbURL = try DatabaseManager.defaultDatabaseURL()
            self.databaseManager = try DatabaseManager(path: dbURL.path)
        } catch {
            self.databaseManager = try! DatabaseManager(path: nil)
            self.errorMessage = "Using temporary in-memory database: \(error.localizedDescription)"
        }
        self.sessionStore = SessionStore(databaseManager: databaseManager)
        super.init()

        setupTranscriberCallback()
        setupHotkeys()
        if !UserDefaults.standard.bool(forKey: "marginvoice.seededDemoSessions.v1") {
            if (try? sessionStore.seedDemoSessionsIfEmpty()) == true {
                UserDefaults.standard.set(true, forKey: "marginvoice.seededDemoSessions.v1")
            }
        }
        refreshHistory()
        applyLaunchArguments()
    }

    private func applyLaunchArguments() {
        let args = ProcessInfo.processInfo.arguments
        if let idx = args.firstIndex(of: "--launch-view"), args.indices.contains(idx + 1) {
            switch args[idx + 1] {
            case "frameworks", "decompress", "reflect": destination = .frameworks
            case "writing", "articulate", "practice": destination = .writing
            case "reading", "read": destination = .reading
            case "history", "journal": destination = .history
            case "session":
                if let first = timelineSummaries.first {
                    openSession(id: first.session.id)
                }
            default: break
            }
        }
    }

    // MARK: - Setup

    private func setupTranscriberCallback() {
        Task { [weak self] in
            guard let self else { return }
            await self.transcriber.setStateHandler { [weak self] state in
                Task { @MainActor [weak self] in
                    self?.whisperState = state
                }
            }
        }
    }

    private func setupHotkeys() {
        hotkeyMonitor.onPress = { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.beginPushToTalk()
            }
        }
        hotkeyMonitor.onRelease = { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.endPushToTalk()
            }
        }
        registeredHotkeys = hotkeyMonitor.start()
    }

    // MARK: - Sessions & Navigation

    public func refreshHistory() {
        do {
            timelineSummaries = try sessionStore.fetchTimelineSummaries()
            frameworkUsageStats = try sessionStore.fetchFrameworkUsageStats()
            if let candidate = try sessionStore.fetchResumeCandidate(),
               !dismissedResumeSessionIds.contains(candidate.id) {
                resumeCandidate = candidate
            } else {
                resumeCandidate = nil
            }
        } catch {
            errorMessage = "Could not load sessions: \(error.localizedDescription)"
        }
    }

    public func startSession(
        framework: ThinkingFramework,
        customTitle: String? = nil,
        intensityPre: Int? = nil
    ) {
        cleanupEmptyActiveSessionIfNeeded()
        do {
            let session = try sessionStore.createSession(
                framework: framework,
                title: customTitle,
                intensityPre: intensityPre
            )
            openSession(id: session.id)
        } catch {
            errorMessage = "Failed to start session: \(error.localizedDescription)"
        }
    }

    public func openSession(id: String) {
        cleanupEmptyActiveSessionIfNeeded(excludingSessionId: id)
        do {
            let detail = try sessionStore.fetchSessionDetail(sessionId: id)
            composingTextStepId = nil
            expandedStepIds = []
            collapsedStepIds = []
            expandedPromptStepIds = []
            activeDetail = detail
            destination = .session(id)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func cleanupEmptyActiveSessionIfNeeded(excludingSessionId: String? = nil) {
        guard let detail = activeDetail,
              detail.session.id != excludingSessionId,
              !isRecording,
              !isTranscribing,
              recordingSessionId != detail.session.id else {
            return
        }
        if (try? sessionStore.deleteSessionIfEmpty(sessionId: detail.session.id)) == true {
            refreshHistory()
        }
    }

    public func deleteSession(id: String) {
        do {
            if let detail = activeDetail, detail.session.id == id {
                stopPlayback()
                for take in detail.takes {
                    if let path = take.audioPath {
                        try? FileManager.default.removeItem(atPath: path)
                    }
                }
                activeDetail = nil
                destination = .frameworks
            }
            try sessionStore.deleteSession(sessionId: id)
            refreshHistory()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    public func selectStep(index: Int) {
        guard let detail = activeDetail else { return }
        let clamped = min(max(0, index), detail.framework.steps.count - 1)
        do {
            _ = try sessionStore.updateCurrentStep(sessionId: detail.session.id, stepIndex: clamped)
            reloadActiveDetail()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    public func nextStep() {
        guard let detail = activeDetail else { return }
        let nextIndex = detail.session.currentStepIndex + 1
        if nextIndex < detail.framework.steps.count {
            selectStep(index: nextIndex)
        } else {
            isCompletionCheckInPresented = true
        }
    }

    public func previousStep() {
        guard let detail = activeDetail else { return }
        selectStep(index: max(0, detail.session.currentStepIndex - 1))
    }

    public func toggleQuestionSelection(_ question: String, forStepId stepId: String) {
        if selectedQuestionByStepId[stepId] == question {
            selectedQuestionByStepId.removeValue(forKey: stepId)
        } else {
            selectedQuestionByStepId[stepId] = question
        }
    }

    public func isStepExpanded(stepId: String, isActive: Bool, hasTakes: Bool) -> Bool {
        if isActive || composingTextStepId == stepId {
            return true
        }
        if activeDetail?.session.isCompleted == true && hasTakes {
            return !collapsedStepIds.contains(stepId)
        }
        return expandedStepIds.contains(stepId)
    }

    public func toggleExpandedStep(_ stepId: String, hasTakes: Bool) {
        if activeDetail?.session.isCompleted == true && hasTakes {
            if collapsedStepIds.contains(stepId) {
                collapsedStepIds.remove(stepId)
            } else {
                collapsedStepIds.insert(stepId)
            }
            return
        }
        if expandedStepIds.contains(stepId) {
            expandedStepIds.remove(stepId)
        } else {
            expandedStepIds.insert(stepId)
        }
    }

    public func togglePromptSection(forStepId stepId: String) {
        if expandedPromptStepIds.contains(stepId) {
            expandedPromptStepIds.remove(stepId)
        } else {
            expandedPromptStepIds.insert(stepId)
        }
    }

    public func startComposingTextNote(forStep overrideStep: FrameworkStepTemplate? = nil) {
        guard activeDetail != nil else { return }
        guard let targetStep = overrideStep ?? currentStep else { return }
        collapsedStepIds.remove(targetStep.id)
        expandedStepIds.insert(targetStep.id)
        composingTextStepId = targetStep.id
    }

    public func cancelComposingTextNote() {
        composingTextStepId = nil
    }

    public func addTextNote(forStep overrideStep: FrameworkStepTemplate? = nil, text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            composingTextStepId = nil
            return
        }
        guard let detail = activeDetail,
              let targetStep = overrideStep ?? currentStep else {
            return
        }

        let chosenQuestion = selectedQuestionByStepId[targetStep.id]
        do {
            _ = try sessionStore.addVoiceTake(
                sessionId: detail.session.id,
                step: targetStep,
                promptQuestion: chosenQuestion,
                transcript: trimmed,
                audioPath: nil,
                durationSeconds: 0,
                whisperModel: nil
            )
            composingTextStepId = nil
            reloadActiveDetail()
            refreshHistory()
            statusBanner = "Saved note on Step \(targetStep.stepNumber): \(targetStep.title)"
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    public func updateSessionTitle(_ title: String) {
        guard let session = activeDetail?.session else { return }
        do {
            _ = try sessionStore.updateSessionTitle(sessionId: session.id, title: title)
            reloadActiveDetail()
            refreshHistory()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    public func updatePreIntensity(_ value: Int) {
        guard let session = activeDetail?.session else { return }
        do {
            _ = try sessionStore.updateIntensity(sessionId: session.id, pre: value, post: nil)
            reloadActiveDetail()
            refreshHistory()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    public func completeActiveSession(intensityPost: Int?) {
        guard let session = activeDetail?.session else { return }
        do {
            _ = try sessionStore.completeSession(sessionId: session.id, intensityPost: intensityPost)
            isCompletionCheckInPresented = false
            reloadActiveDetail()
            refreshHistory()
            statusBanner = "Session completed"
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    public func reopenActiveSession() {
        guard let session = activeDetail?.session else { return }
        do {
            _ = try sessionStore.reopenSession(sessionId: session.id)
            reloadActiveDetail()
            refreshHistory()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func reloadActiveDetail() {
        guard let id = activeDetail?.session.id else { return }
        if let updated = try? sessionStore.fetchSessionDetail(sessionId: id) {
            activeDetail = updated
        }
    }

    // MARK: - Voice Capture & WhisperKit

    public func toggleRecording() {
        if isRecording {
            endPushToTalk()
        } else {
            beginPushToTalk()
        }
    }

    public func beginPushToTalk(forStep overrideStep: FrameworkStepTemplate? = nil) {
        guard !isRecording, !isTranscribing else { return }
        guard let detail = activeDetail else {
            errorMessage = "Start or open a framework session before recording."
            return
        }
        guard let targetStep = overrideStep ?? currentStep else {
            errorMessage = "Select a framework step first."
            return
        }

        if overrideStep != nil, targetStep.stepNumber - 1 != detail.session.currentStepIndex {
            selectStep(index: targetStep.stepNumber - 1)
        }

        let chosenQuestion = selectedQuestionByStepId[targetStep.id]

        Task { [weak self] in
            guard let self else { return }
            let granted = await AudioRecorder.requestMicrophonePermission()
            guard granted else {
                self.errorMessage = AudioRecorderError.permissionDenied.localizedDescription
                return
            }

            do {
                self.recordingSessionId = detail.session.id
                self.recordingStep = targetStep
                self.recordingPromptQuestion = chosenQuestion
                self.waveformLevels = Array(repeating: 0.08, count: 24)
                self.currentAudioLevel = 0.08
                self.recordingDuration = 0
                self.recordingStartedAt = Date()

                try self.audioRecorder.startRecording { [weak self] level in
                    Task { @MainActor [weak self] in
                        guard let self, self.isRecording else { return }
                        let clamped = max(0.08, min(1.0, level))
                        self.currentAudioLevel = clamped
                        var updated = self.waveformLevels
                        if !updated.isEmpty {
                            updated.removeFirst()
                        }
                        updated.append(clamped)
                        self.waveformLevels = updated
                    }
                }

                self.isRecording = true
                self.setKeepScreenAwake(true)
                self.hudController.show()

                self.recordingTimer?.invalidate()
                self.recordingTimer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
                    Task { @MainActor [weak self] in
                        guard let self, let start = self.recordingStartedAt, self.isRecording else { return }
                        self.recordingDuration = Date().timeIntervalSince(start)
                    }
                }
            } catch {
                self.recordingSessionId = nil
                self.recordingStep = nil
                self.recordingPromptQuestion = nil
                self.isRecording = false
                self.setKeepScreenAwake(false)
                self.errorMessage = "Failed to start recording: \(error.localizedDescription)"
            }
        }
    }

    public func endPushToTalk() {
        guard isRecording else { return }
        recordingTimer?.invalidate()
        recordingTimer = nil
        isRecording = false
        setKeepScreenAwake(false)
        currentAudioLevel = 0.08

        let sessionId = recordingSessionId ?? activeDetail?.session.id
        let targetStep = recordingStep ?? currentStep
        let promptQuestion = recordingPromptQuestion
        recordingSessionId = nil
        recordingStep = nil
        recordingPromptQuestion = nil

        do {
            let recorded = try audioRecorder.stopRecording(saveClip: saveAudioClips)
            guard let sessionId, let step = targetStep else {
                hudController.hide()
                return
            }

            isTranscribing = true
            let modelName = selectedModelName

            Task { [weak self] in
                guard let self else { return }
                do {
                    let result = try await self.transcriber.transcribe(
                        samples: recorded.samples,
                        modelName: modelName
                    )
                    _ = try self.sessionStore.addVoiceTake(
                        sessionId: sessionId,
                        step: step,
                        promptQuestion: promptQuestion,
                        transcript: result.text,
                        audioPath: recorded.audioFileURL?.path,
                        durationSeconds: recorded.durationSeconds,
                        whisperModel: result.model
                    )
                    self.reloadActiveDetail()
                    self.refreshHistory()
                    self.statusBanner = "Saved take on Step \(step.stepNumber): \(step.title)"
                } catch {
                    self.errorMessage = error.localizedDescription
                }
                self.isTranscribing = false
                self.hudController.hide()
            }
        } catch {
            isTranscribing = false
            hudController.hide()
            errorMessage = "Failed to finish recording: \(error.localizedDescription)"
        }
    }

    public func preloadWhisperModel() {
        let model = selectedModelName
        Task { [weak self] in
            guard let self else { return }
            do {
                try await self.transcriber.prepareModel(modelName: model)
                self.statusBanner = "WhisperKit model \(model) ready on-device."
            } catch {
                self.errorMessage = "Model load failed: \(error.localizedDescription)"
            }
        }
    }

    // MARK: - Take Editing & Playback

    public func updateTakeTranscript(_ take: VoiceTake, text: String) {
        do {
            _ = try sessionStore.updateVoiceTakeTranscript(takeId: take.id, editedTranscript: text)
            reloadActiveDetail()
            refreshHistory()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    public func deleteTake(_ take: VoiceTake) {
        do {
            if playingTakeId == take.id {
                stopPlayback()
            }
            if let path = take.audioPath {
                try? FileManager.default.removeItem(atPath: path)
            }
            try sessionStore.deleteVoiceTake(takeId: take.id)
            reloadActiveDetail()
            refreshHistory()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    public func togglePlayback(for take: VoiceTake) {
        if playingTakeId == take.id {
            stopPlayback()
            return
        }
        guard let path = take.audioPath, FileManager.default.fileExists(atPath: path) else {
            errorMessage = "Audio clip is no longer available on disk."
            return
        }
        do {
            stopPlayback()
            let player = try AVAudioPlayer(contentsOf: URL(fileURLWithPath: path))
            player.delegate = self
            player.play()
            audioPlayer = player
            playingTakeId = take.id
        } catch {
            errorMessage = "Unable to play audio clip: \(error.localizedDescription)"
        }
    }

    public func stopPlayback() {
        audioPlayer?.stop()
        audioPlayer = nil
        playingTakeId = nil
    }

    nonisolated public func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor [weak self] in
            self?.playingTakeId = nil
            self?.audioPlayer = nil
        }
    }

    private func setKeepScreenAwake(_ awake: Bool) {
        if awake {
            if recordingActivity == nil {
                recordingActivity = ProcessInfo.processInfo.beginActivity(
                    options: [.idleDisplaySleepDisabled, .userInitiated],
                    reason: "Recording voice reflection in MarginVoice"
                )
            }
        } else if let activity = recordingActivity {
            ProcessInfo.processInfo.endActivity(activity)
            recordingActivity = nil
        }
    }

    // MARK: - Export

    public func exportActiveSessionMarkdown() {
        guard let detail = activeDetail else { return }
        saveMarkdown(filename: SessionMarkdownExporter.suggestedFilename(for: detail.session), item: "session") {
            SessionMarkdownExporter.export(detail: detail)
        }
    }

    public func exportJournalMarkdown() {
        let exportedAt = Date()
        saveMarkdown(filename: JournalMarkdownExporter.suggestedFilename(exportedAt: exportedAt), item: "journal") {
            try JournalMarkdownExporter.export(databaseManager: databaseManager, exportedAt: exportedAt)
        }
    }

    private func saveMarkdown(filename: String, item: String, contents: () throws -> String) {
        let panel = NSSavePanel()
        panel.canCreateDirectories = true
        panel.nameFieldStringValue = filename
        if let mdType = UTType(filenameExtension: "md") {
            panel.allowedContentTypes = [mdType, .plainText]
        } else {
            panel.allowedContentTypes = [.plainText]
        }

        if panel.runModal() == .OK, let url = panel.url {
            do {
                let markdown = try contents()
                try markdown.write(to: url, atomically: true, encoding: .utf8)
                statusBanner = "Exported \(item) to \(url.lastPathComponent)"
            } catch {
                errorMessage = "Export failed: \(error.localizedDescription)"
            }
        }
    }
}
