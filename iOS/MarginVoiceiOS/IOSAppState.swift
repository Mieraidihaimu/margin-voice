import AVFoundation
import Foundation
import MarginVoiceCore
import SwiftUI
import UIKit

enum IOSTab: Hashable {
    case frameworks
    case writing
    case reading
    case history
}

@MainActor
final class IOSAppState: NSObject, ObservableObject, AVAudioPlayerDelegate {
    let databaseManager: DatabaseManager
    let sessionStore: SessionStore
    private let audioRecorder = AudioRecorder()
    private let transcriber = WhisperTranscriber()
    lazy var writingState: WritingPracticeState = WritingPracticeState(
        databaseManager: databaseManager,
        audioRecorder: audioRecorder,
        transcriber: transcriber,
        modelNameProvider: { [weak self] in
            self?.selectedModelName ?? "openai_whisper-tiny.en"
        }
    )
    lazy var readingState: ReadingPracticeState = ReadingPracticeState(
        databaseManager: databaseManager,
        audioRecorder: audioRecorder,
        transcriber: transcriber,
        modelNameProvider: { [weak self] in
            self?.selectedModelName ?? "openai_whisper-tiny.en"
        }
    )

    @Published var selectedTab: IOSTab = .frameworks
    @Published var frameworksNavPath: [String] = []
    @Published var historyNavPath: [String] = []
    @Published var frameworks: [ThinkingFramework] = FrameworkCatalog.all
    @Published var timelineSummaries: [SessionTimelineSummary] = []
    @Published var activeDetail: SessionDetail?
    @Published var editingTakeId: String?
    @Published var composingTextStepId: String?
    @Published var selectedQuestionByStepId: [String: String] = [:]
    @Published var expandedStepIds: Set<String> = []
    @Published var collapsedStepIds: Set<String> = []
    @Published var expandedPromptStepIds: Set<String> = []
    @Published var historyCategoryFilter: FrameworkCategory?
    @Published var historyHighReliefOnly: Bool = false
    @Published var journalFilter: JournalEntryFilter = .all
    @Published var frameworkSearchText: String = ""
    @Published var frameworkFilter: FrameworkPickerFilter = .all
    @Published var pinnedFrameworkIds: [String] = PinnedFrameworkStore.loadPinnedIds()
    @Published var frameworkUsageStats: [String: FrameworkUsageStats] = [:]
    @Published var resumeCandidate: ResumeSessionCandidate?
    @Published var dismissedResumeSessionIds: Set<String> = []
    @Published var previewedFramework: ThinkingFramework?

    var isEditingTake: Bool {
        editingTakeId != nil || composingTextStepId != nil
    }

    @Published var isCompletionCheckInPresented: Bool = false
    @Published var isSettingsPresented: Bool = false

    @Published var isRecording: Bool = false
    @Published var isTranscribing: Bool = false
    @Published var currentAudioLevel: Float = 0.1
    @Published var waveformLevels: [Float] = Array(repeating: 0.1, count: 20)
    @Published var recordingDuration: TimeInterval = 0
    @Published var whisperState: WhisperPipelineState = .idle
    @Published var selectedModelName: String = "openai_whisper-tiny.en"
    @Published var saveAudioClips: Bool = true

    @Published var errorMessage: String?
    @Published var statusToast: String?
    @Published var playingTakeId: String?

    private var recordingTimer: Timer?
    private var recordingStartedAt: Date?
    private var recordingSessionId: String?
    private var recordingStep: FrameworkStepTemplate?
    private var recordingPromptQuestion: String?
    private var audioPlayer: AVAudioPlayer?

    var currentStep: FrameworkStepTemplate? {
        guard let detail = activeDetail else { return nil }
        let idx = min(max(0, detail.session.currentStepIndex), max(0, detail.framework.steps.count - 1))
        return detail.framework.steps.indices.contains(idx) ? detail.framework.steps[idx] : nil
    }

    var filteredFrameworks: [ThinkingFramework] {
        FrameworkCatalog.filtered(
            filter: frameworkFilter,
            query: frameworkSearchText,
            pinnedIds: pinnedFrameworkIds,
            usageStats: frameworkUsageStats
        )
    }

    var quickAccessFrameworks: [ThinkingFramework] {
        PinnedFrameworkStore.quickAccessFrameworks(
            from: frameworks,
            pinnedIds: pinnedFrameworkIds,
            usageStats: frameworkUsageStats
        )
    }

    func isPinned(_ frameworkId: String) -> Bool {
        pinnedFrameworkIds.contains(frameworkId)
    }

    func togglePin(frameworkId: String) {
        pinnedFrameworkIds = PinnedFrameworkStore.togglePin(frameworkId: frameworkId)
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    func dismissResumeCandidate() {
        if let id = resumeCandidate?.id {
            dismissedResumeSessionIds.insert(id)
        }
        resumeCandidate = nil
    }

    var filteredTimelineSummaries: [SessionTimelineSummary] {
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

    var journalEntries: [JournalEntry] {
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

    var journalInsights: JournalInsightsSummary {
        JournalFeed.summarize(
            sessions: filteredTimelineSummaries,
            writingAttempts: writingState.overview.recentAttempts,
            readingAttempts: readingState.overview.recentAttempts
        )
    }

    override init() {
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
        if let idx = args.firstIndex(of: "--launch-tab"), args.indices.contains(idx + 1) {
            switch args[idx + 1] {
            case "frameworks", "reflect", "decompress": selectedTab = .frameworks
            case "writing", "practice", "speak", "articulate": selectedTab = .writing
            case "reading", "read": selectedTab = .reading
            case "session":
                selectedTab = .frameworks
                if let latest = timelineSummaries.first {
                    openSession(id: latest.session.id, in: .frameworks)
                }
            case "history", "journal": selectedTab = .history
            default: break
            }
        }
    }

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

    func refreshHistory() {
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

    func startSession(framework: ThinkingFramework, customTitle: String? = nil, intensityPre: Int? = nil) {
        previewedFramework = nil
        do {
            let session = try sessionStore.createSession(
                framework: framework,
                title: customTitle,
                intensityPre: intensityPre
            )
            openSession(id: session.id, in: .frameworks)
        } catch {
            errorMessage = "Failed to start session: \(error.localizedDescription)"
        }
    }

    func updatePreIntensity(_ value: Int) {
        guard let session = activeDetail?.session else { return }
        do {
            _ = try sessionStore.updateIntensity(sessionId: session.id, pre: value, post: nil)
            reloadActiveDetail()
            refreshHistory()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func openSession(id: String, in tab: IOSTab? = nil) {
        do {
            let detail = try sessionStore.fetchSessionDetail(sessionId: id)
            editingTakeId = nil
            composingTextStepId = nil
            expandedStepIds = []
            collapsedStepIds = []
            expandedPromptStepIds = []
            activeDetail = detail
            let requestedTab = tab ?? selectedTab
            let targetTab: IOSTab = (requestedTab == .writing || requestedTab == .reading) ? .frameworks : requestedTab
            selectedTab = targetTab
            switch targetTab {
            case .frameworks:
                frameworksNavPath = [id]
            case .history, .writing, .reading:
                historyNavPath = [id]
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func handleNavigationPop(oldPath: [String], newPath: [String]) {
        let poppedIds = oldPath.filter { !newPath.contains($0) }
        guard !poppedIds.isEmpty else { return }

        for sessionId in poppedIds {
            if let playingId = playingTakeId,
               activeDetail?.takes.contains(where: { $0.id == playingId }) == true {
                stopPlayback()
            }
            editingTakeId = nil

            let isRecordingThisSession = isRecording && recordingSessionId == sessionId
            let isTranscribingThisSession = isTranscribing && (activeDetail?.session.id == sessionId)
            if !isRecordingThisSession && !isTranscribingThisSession {
                _ = try? sessionStore.deleteSessionIfEmpty(sessionId: sessionId)
            }
            if activeDetail?.session.id == sessionId {
                activeDetail = nil
            }
        }
        refreshHistory()
    }

    func deleteSession(id: String) {
        do {
            frameworksNavPath.removeAll { $0 == id }
            historyNavPath.removeAll { $0 == id }
            if let detail = activeDetail, detail.session.id == id {
                stopPlayback()
                editingTakeId = nil
                for take in detail.takes {
                    if let path = take.audioPath {
                        try? FileManager.default.removeItem(atPath: path)
                    }
                }
                activeDetail = nil
            }
            try sessionStore.deleteSession(sessionId: id)
            refreshHistory()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func selectStep(index: Int) {
        guard let detail = activeDetail else { return }
        let clamped = min(max(0, index), detail.framework.steps.count - 1)
        do {
            _ = try sessionStore.updateCurrentStep(sessionId: detail.session.id, stepIndex: clamped)
            reloadActiveDetail()
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func nextStep() {
        guard let detail = activeDetail else { return }
        let nextIndex = detail.session.currentStepIndex + 1
        if nextIndex < detail.framework.steps.count {
            selectStep(index: nextIndex)
        } else {
            isCompletionCheckInPresented = true
        }
    }

    func previousStep() {
        guard let detail = activeDetail else { return }
        selectStep(index: max(0, detail.session.currentStepIndex - 1))
    }

    func toggleQuestionSelection(_ question: String, forStepId stepId: String) {
        if selectedQuestionByStepId[stepId] == question {
            selectedQuestionByStepId.removeValue(forKey: stepId)
        } else {
            selectedQuestionByStepId[stepId] = question
        }
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    func isStepExpanded(stepId: String, isActive: Bool, hasTakes: Bool) -> Bool {
        if isActive || composingTextStepId == stepId {
            return true
        }
        if activeDetail?.session.isCompleted == true && hasTakes {
            return !collapsedStepIds.contains(stepId)
        }
        return expandedStepIds.contains(stepId)
    }

    func toggleExpandedStep(_ stepId: String, hasTakes: Bool) {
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

    func togglePromptSection(forStepId stepId: String) {
        if expandedPromptStepIds.contains(stepId) {
            expandedPromptStepIds.remove(stepId)
        } else {
            expandedPromptStepIds.insert(stepId)
        }
    }

    func startComposingTextNote(forStep overrideStep: FrameworkStepTemplate? = nil) {
        guard let detail = activeDetail else { return }
        guard let targetStep = overrideStep ?? currentStep else { return }
        editingTakeId = nil
        collapsedStepIds.remove(targetStep.id)
        expandedStepIds.insert(targetStep.id)
        if overrideStep == nil, targetStep.stepNumber - 1 != detail.session.currentStepIndex {
            selectStep(index: targetStep.stepNumber - 1)
        }
        composingTextStepId = targetStep.id
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    func cancelComposingTextNote() {
        composingTextStepId = nil
    }

    func addTextNote(forStep overrideStep: FrameworkStepTemplate? = nil, text: String) {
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
            showToast("Saved note on Step \(targetStep.stepNumber)")
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func completeActiveSession(intensityPost: Int?) {
        guard let session = activeDetail?.session else { return }
        do {
            _ = try sessionStore.completeSession(sessionId: session.id, intensityPost: intensityPost)
            isCompletionCheckInPresented = false
            reloadActiveDetail()
            refreshHistory()
            showToast("Session completed")
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func reopenActiveSession() {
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

    // MARK: - Voice Capture

    func toggleRecording() {
        if isRecording {
            endPushToTalk()
        } else {
            beginPushToTalk()
        }
    }

    func beginPushToTalk(forStep overrideStep: FrameworkStepTemplate? = nil) {
        guard !isRecording, !isTranscribing else { return }
        guard let detail = activeDetail else {
            errorMessage = "Choose a framework first to start speaking."
            return
        }
        guard let targetStep = overrideStep ?? currentStep else {
            errorMessage = "Select a step first."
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
                self.waveformLevels = Array(repeating: 0.1, count: 20)
                self.currentAudioLevel = 0.1
                self.recordingDuration = 0
                self.recordingStartedAt = Date()

                try self.audioRecorder.startRecording { [weak self] level in
                    Task { @MainActor [weak self] in
                        guard let self, self.isRecording else { return }
                        let clamped = max(0.1, min(1.0, level))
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
                UIImpactFeedbackGenerator(style: .medium).impactOccurred()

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
                self.errorMessage = "Failed to start recording: \(error.localizedDescription)"
            }
        }
    }

    func endPushToTalk() {
        guard isRecording else { return }
        recordingTimer?.invalidate()
        recordingTimer = nil
        isRecording = false
        currentAudioLevel = 0.1
        UIImpactFeedbackGenerator(style: .light).impactOccurred()

        let sessionId = recordingSessionId ?? activeDetail?.session.id
        let targetStep = recordingStep ?? currentStep
        let promptQuestion = recordingPromptQuestion
        recordingSessionId = nil
        recordingStep = nil
        recordingPromptQuestion = nil

        do {
            let recorded = try audioRecorder.stopRecording(saveClip: saveAudioClips)
            guard let sessionId, let step = targetStep else { return }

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
                    self.showToast("Saved on Step \(step.stepNumber)")
                } catch {
                    self.errorMessage = error.localizedDescription
                }
                self.isTranscribing = false
            }
        } catch {
            isTranscribing = false
            errorMessage = "Failed to finish recording: \(error.localizedDescription)"
        }
    }

    func preloadWhisperModel() {
        let model = selectedModelName
        Task { [weak self] in
            guard let self else { return }
            do {
                try await self.transcriber.prepareModel(modelName: model)
                self.showToast("WhisperKit ready")
            } catch {
                self.errorMessage = "Model load failed: \(error.localizedDescription)"
            }
        }
    }

    // MARK: - Takes & Playback

    func updateTakeTranscript(_ take: VoiceTake, text: String) {
        do {
            _ = try sessionStore.updateVoiceTakeTranscript(takeId: take.id, editedTranscript: text)
            reloadActiveDetail()
            refreshHistory()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func deleteTake(_ take: VoiceTake) {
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

    func togglePlayback(for take: VoiceTake) {
        if playingTakeId == take.id {
            stopPlayback()
            return
        }
        guard let path = take.audioPath, FileManager.default.fileExists(atPath: path) else {
            errorMessage = "Audio clip is unavailable."
            return
        }
        do {
            stopPlayback()
            try AudioRecorder.configureAudioSessionForPlayback()
            let player = try AVAudioPlayer(contentsOf: URL(fileURLWithPath: path))
            player.delegate = self
            player.play()
            audioPlayer = player
            playingTakeId = take.id
        } catch {
            errorMessage = "Unable to play audio clip: \(error.localizedDescription)"
        }
    }

    func stopPlayback() {
        audioPlayer?.stop()
        audioPlayer = nil
        playingTakeId = nil
    }

    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor [weak self] in
            self?.playingTakeId = nil
            self?.audioPlayer = nil
        }
    }

    func exportMarkdownFileURL() -> URL? {
        guard let detail = activeDetail else { return nil }
        let markdown = SessionMarkdownExporter.export(detail: detail)
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent(SessionMarkdownExporter.suggestedFilename(for: detail.session))
        try? markdown.write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    private func showToast(_ message: String) {
        statusToast = message
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(2.5))
            if self?.statusToast == message {
                self?.statusToast = nil
            }
        }
    }
}
