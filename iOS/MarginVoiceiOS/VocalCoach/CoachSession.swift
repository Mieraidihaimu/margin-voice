import AVFoundation
import Combine
import MarginVoiceCore
import ModelServingClient

@MainActor
final class CoachSession: ObservableObject {
    static let maxWords = 48
    static let maxCharacters = 4096
    private static let voice = "bf_emma"

    struct Take: Sendable {
        let audio: PracticeAudio
        let contour: VoiceContour
        let vowel: VowelReading?

        @concurrent
        static func analyse(_ audio: PracticeAudio, prompt: PracticeSentence,
                            timings: [Int: Range<Double>]?, matchedPrompt: Bool = true) async -> Take {
            let contour = VoiceContour.make(VoiceFrame.measure(audio), duration: audio.duration,
                                            words: prompt.words, timings: timings)
            let focus = matchedPrompt && prompt.words.count == 1 ? BritishVowelGuide.bundled[prompt.words[0].key] : nil
            let vowel = focus?.supportsMeasurement == true && !Task.isCancelled ? VowelAnalysis.measure(audio) : nil
            return Take(audio: audio, contour: contour, vowel: vowel)
        }
    }

    enum Activity {
        case ready, requesting, recording, synthesising, analysing
    }

    enum Playback {
        case reference, latest, previous, referenceWord, myWord, comparePrevious, compareLatest

        var isComparison: Bool { self == .comparePrevious || self == .compareLatest }

        var status: String {
            switch self {
            case .reference: "Listening to Emma…"
            case .latest: "Playing your latest take…"
            case .previous: "Playing your previous take…"
            case .referenceWord: "Playing Emma’s word…"
            case .myWord: "Playing your word…"
            case .comparePrevious: "Comparing · Previous take"
            case .compareLatest: "Comparing · Latest take"
            }
        }
    }

    struct WordCoaching {
        let word: String
        let finding: Finding?
        let observation: String?
        let tip: String?
        let drillPrompt: String
        let referenceAudio: PracticeAudio?
        let myAudio: PracticeAudio?
    }

    private struct SavedPractice {
        let prompt: PracticeSentence
        let reference: Take
        let latest: Take?
        let previous: Take?
        let review: PracticeReview
        let selectedWord: Int
        let findingIndex: Int?
    }

    @Published private(set) var prompt = PracticeSentence("The red bus went past the glass shop.")
    @Published private(set) var activity = Activity.ready
    @Published private(set) var playback: Playback?
    @Published private(set) var notice: String?
    @Published private(set) var review = PracticeReview()
    @Published private(set) var history = PracticeHistory()
    @Published private(set) var findingIndex: Int?
    @Published private(set) var selectedWord: Int?
    @Published private(set) var latest: Take?
    @Published private(set) var previous: Take?
    @Published private(set) var reference: Take?
    @Published private(set) var waveformLevels = Array(repeating: Float.zero, count: 24)
    @Published private(set) var heardReference = false
    @Published private var saved: SavedPractice?

    private let voiceModels: IOSVoiceModels
    private let audioRecorder: AudioRecorder
    private var operation: Task<Void, Never>?
    private var recordingTimer: Task<Void, Never>?
    private var recordingID: UUID?
    private var player: AVAudioPlayer?
    private var playbackTimer: Task<Void, Never>?

    init(voiceModels: IOSVoiceModels, audioRecorder: AudioRecorder) {
        self.voiceModels = voiceModels
        self.audioRecorder = audioRecorder
    }

    var inDrill: Bool { saved != nil }
    var canHear: Bool { Self.canPractise(prompt) }
    var canEdit: Bool { !inDrill && (activity == .ready || activity == .synthesising) }
    var canRecord: Bool { canHear && heardReference && reference != nil }

    static func canPractise(_ prompt: PracticeSentence) -> Bool {
        (1...maxWords).contains(prompt.words.count) && prompt.text.unicodeScalars.count <= maxCharacters
    }

    var status: String {
        if let notice { return notice }
        switch activity {
        case .requesting: return "Waiting for microphone access…"
        case .recording: return "Recording · Speak at your own pace."
        case .synthesising: return "Preparing Emma’s example…"
        case .analysing: return "Reviewing your take…"
        case .ready:
            if let playback { return playback.status }
            if canHear && !heardReference && (voiceModels.hasSpeechModel || reference != nil) {
                return "Hear Emma read the prompt before recording."
            }
            return ""
        }
    }

    var drillHint: String? {
        guard let saved, let index = saved.findingIndex else { return nil }
        return saved.review.findings[index].action
    }

    var selectedCoaching: WordCoaching? {
        guard let index = selectedWord, prompt.words.indices.contains(index) else { return nil }
        let word = prompt.words[index]
        let guide = BritishVowelGuide.bundled
        let finding = findingIndex.map { review.findings[$0] }
        let closeVowel = review.comparedVowel && finding == nil
        let pair = guide.linkingR(in: prompt, after: index)
        let cue = pair.map { "Try a light /r/ as you join “\($0)”." } ?? guide[word.key]?.cue
        return WordCoaching(
            word: word.text,
            finding: finding,
            observation: finding?.observation ?? (closeVowel ? "Your vowel sounded close to Emma’s." : nil),
            tip: finding?.action ?? cue,
            drillPrompt: pair ?? word.text,
            referenceAudio: wordClip(index, in: reference),
            myAudio: wordClip(index, in: latest)
        )
    }

    private func wordClip(_ index: Int, in take: Take?) -> PracticeAudio? {
        guard prompt.words.count > 1, let take, let range = take.contour.ranges[index] else { return nil }
        return take.audio.clip(range)
    }

    func moveFinding(_ delta: Int) {
        let items = review.findings
        guard activity == .ready, !items.isEmpty else { return }
        let index = ((findingIndex ?? (delta > 0 ? -1 : 0)) + delta + items.count) % items.count
        selectWord(items[index].index)
        findingIndex = index
    }

    func startWordDrill() {
        guard !inDrill, activity == .ready, let selectedWord, let reference,
              prompt.words.count > 1, let coaching = selectedCoaching else { return }
        let original = SavedPractice(prompt: prompt, reference: reference, latest: latest, previous: previous,
                                     review: review, selectedWord: selectedWord, findingIndex: findingIndex)
        edit(coaching.drillPrompt)
        saved = original
        toggleHear()
    }

    func returnToSentence() {
        guard let saved, activity == .ready || activity == .synthesising else { return }
        endPractice()
        prompt = saved.prompt
        reference = saved.reference
        latest = saved.latest
        previous = saved.previous
        review = saved.review
        selectedWord = saved.selectedWord
        findingIndex = saved.findingIndex
        heardReference = true
        notice = nil
        self.saved = nil
    }

    func edit(_ text: String) {
        let newPrompt = PracticeSentence(text)
        guard canEdit, Self.canPractise(newPrompt), newPrompt.text != prompt.text else { return }
        endPractice()
        prompt = newPrompt
        reference = nil
        latest = nil
        previous = nil
        findingIndex = nil
        review = PracticeReview()
        selectedWord = nil
        notice = nil
        heardReference = false
    }

    func selectWord(_ index: Int) {
        guard activity == .ready, prompt.words.indices.contains(index) else { return }
        if index != selectedWord && (playback == .referenceWord || playback == .myWord) { stopPlayback() }
        selectedWord = index
        findingIndex = review.findings.firstIndex { $0.index == index }
        notice = nil
    }

    func toggleHear() {
        if playback == .reference {
            stopPlayback()
            return
        }
        guard activity == .ready, canHear else { return }
        stopPlayback()
        notice = nil
        if let reference {
            play(reference.audio, source: .reference)
            return
        }
        guard voiceModels.canSynthesize else { return }

        activity = .synthesising
        let prompt = prompt
        operation = Task { [weak self, voiceModels] in
            do {
                let speech = try await voiceModels.synthesizeDetailed(prompt.text, voice: Self.voice)
                let reference = try await Self.analyseReference(speech, prompt: prompt)
                guard let self, !Task.isCancelled else { return }
                self.reference = reference
                self.activity = .ready
                self.play(reference.audio, source: .reference)
            } catch {
                guard let self, !Task.isCancelled else { return }
                self.activity = .ready
                if !(error is CancellationError) { self.notice = error.localizedDescription }
            }
        }
    }

    @concurrent
    private static func analyseReference(_ speech: ModelServingClient.DetailedSpeech, prompt: PracticeSentence) async throws -> Take {
        try Task.checkCancellation()
        let audio = try PracticeAudio.decodeWAV(speech.audio)
        let words = speech.words.map { PracticeSentence.TimedWord(text: $0.text, start: $0.start, end: $0.end) }
        let timings = prompt.matchTimings(words, duration: audio.duration)
        return await Take.analyse(audio, prompt: prompt, timings: timings.isEmpty ? nil : timings)
    }

    func replay(_ audio: PracticeAudio, source: Playback) {
        guard activity == .ready else { return }
        if playback == source {
            stopPlayback()
            return
        }
        stopPlayback()
        notice = nil
        play(audio, source: source)
    }

    func compareTakes() {
        guard activity == .ready, let previous, let latest else { return }
        if playback?.isComparison == true {
            stopPlayback()
            return
        }
        stopPlayback()
        notice = nil
        play(previous.audio, source: .comparePrevious, followedBy: latest.audio)
    }

    func toggleRecording() {
        switch activity {
        case .ready:
            guard canRecord else { return }
            stopPlayback()
            notice = nil
            activity = .requesting
            operation = Task { [weak self] in await self?.startRecording() }
        case .recording:
            finishRecording()
        case .requesting, .synthesising, .analysing:
            break
        }
    }

    func endPractice() {
        operation?.cancel()
        operation = nil
        recordingTimer?.cancel()
        recordingTimer = nil
        if recordingID != nil {
            _ = try? audioRecorder.stopRecording(saveClip: false)
            deactivateAudioSession()
        }
        recordingID = nil
        waveformLevels = Array(repeating: 0, count: waveformLevels.count)
        stopPlayback()
        activity = .ready
    }

    func interruptAudio() {
        switch activity {
        case .recording, .requesting:
            endPractice()
            notice = "Recording interrupted. Try another take."
        case .ready:
            stopPlayback()
        case .synthesising, .analysing:
            break
        }
    }

    private func startRecording() async {
        let allowed = await AudioRecorder.requestMicrophonePermission()
        guard !Task.isCancelled else { return }
        guard allowed else {
            activity = .ready
            notice = "Allow microphone access for MarginVoice in Settings."
            return
        }
        do {
            let id = UUID()
            try audioRecorder.startRecording { [weak self] level in
                Task { @MainActor [weak self] in
                    guard let self, self.recordingID == id else { return }
                    var levels = self.waveformLevels
                    levels.removeFirst()
                    levels.append(level)
                    self.waveformLevels = levels
                }
            }
            recordingID = id
            activity = .recording
            let limit = prompt.words.count == 1 ? 6 : 32
            recordingTimer = Task { [weak self] in
                try? await Task.sleep(for: .seconds(limit))
                if !Task.isCancelled { self?.finishRecording() }
            }
        } catch {
            if !audioRecorder.isRecording { deactivateAudioSession() }
            activity = .ready
            notice = error.localizedDescription
        }
    }

    private func finishRecording() {
        recordingTimer?.cancel()
        recordingTimer = nil
        recordingID = nil
        waveformLevels = Array(repeating: 0, count: waveformLevels.count)

        let recording: RecordedAudio
        do {
            recording = try audioRecorder.stopRecording(saveClip: false)
        } catch {
            deactivateAudioSession()
            activity = .ready
            notice = error.localizedDescription
            return
        }
        deactivateAudioSession()
        guard recording.samples.count >= 3_200, let reference else {
            activity = .ready
            notice = "Speak for a moment before stopping the recording."
            return
        }

        activity = .analysing
        let prompt = prompt
        let audio = PracticeAudio(samples: recording.samples, sampleRate: AudioRecorder.targetSampleRate)
        operation = Task { [weak self, voiceModels] in
            let useWhisper = voiceModels.hasTranscriptionModel
            let result = useWhisper ? try? await voiceModels.transcribeDetailed(samples: audio.samples) : nil
            guard !Task.isCancelled else { return }
            let text = result?.text.trimmingCharacters(in: .whitespacesAndNewlines)
            let transcript = text?.isEmpty == false ? text : nil
            let canCompare = prompt.canCompare(transcript)
            let timings = result.map { transcription in
                let words = transcription.segments.flatMap { segment -> [PracticeSentence.TimedWord] in
                    guard let aligned = segment.words, !aligned.isEmpty else {
                        return [.init(text: segment.text, start: nil, end: nil)]
                    }
                    return aligned.map { .init(text: $0.text, start: $0.start, end: $0.end) }
                }
                return prompt.matchTimings(words, duration: audio.duration)
            }
            let wordTimings = prompt.words.count == 1 && canCompare && timings?.isEmpty == true ? nil : timings
            let measured = await Take.analyse(audio, prompt: prompt, timings: wordTimings, matchedPrompt: canCompare)
            guard let self, !Task.isCancelled else { return }
            var review = PracticeReview.make(prompt: prompt, take: measured, reference: reference,
                                             canCompare: canCompare, transcript: transcript)
            review.transcriptionFailed = useWhisper && transcript == nil
            self.previous = self.latest
            self.latest = measured
            self.review = review
            self.history.record(review)
            self.findingIndex = review.findings.indices.first
            self.selectedWord = review.findings.first?.index ?? (prompt.words.count == 1 ? 0 : nil)
            self.activity = .ready
        }
    }

    private func play(_ audio: PracticeAudio, source: Playback, followedBy next: PracticeAudio? = nil) {
        do {
            try AudioRecorder.configureAudioSessionForPlayback()
            let player = try AVAudioPlayer(data: audio.wav)
            guard player.play() else { throw CocoaError(.fileReadCorruptFile) }
            self.player = player
            playback = source
            playbackTimer = Task { [weak self] in
                while !Task.isCancelled && player.isPlaying {
                    try? await Task.sleep(for: .milliseconds(50))
                }
                guard !Task.isCancelled, let self else { return }
                if let next {
                    try? await Task.sleep(for: .milliseconds(350))
                    guard !Task.isCancelled else { return }
                    self.play(next, source: .compareLatest)
                } else {
                    if source == .reference { self.heardReference = true }
                    self.stopPlayback()
                }
            }
        } catch {
            stopPlayback()
            deactivateAudioSession()
            notice = "Audio couldn’t play. Check your audio output."
        }
    }

    func stopPlayback() {
        playbackTimer?.cancel()
        playbackTimer = nil
        if let player {
            player.stop()
            self.player = nil
            deactivateAudioSession()
        }
        playback = nil
    }

    private func deactivateAudioSession() {
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }
}
