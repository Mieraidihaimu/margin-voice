import MarginVoiceUI
import AVFoundation
import Combine
import SwiftUI

struct IOSVocalCoachView: View {
    @ObservedObject var session: CoachSession
    @ObservedObject var voiceModels: IOSVoiceModels
    let isSelected: Bool

    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.openURL) private var openURL
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var editing = false
    @State private var showingCredits = false

    private let referenceColor = Color(uiColor: .systemTeal)
    private let takeColor = Color(uiColor: .systemPurple)
    private var recording: Bool { session.activity == .recording }
    private var reviewing: Bool { session.activity == .ready && session.latest != nil }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                promptCard
                modelSetup
                if session.inDrill, session.latest == nil, let hint = session.drillHint {
                    Text(hint).font(.callout)
                }
                if let latest = session.latest {
                    takeControls(latest)
                }
                if reviewing {
                    reviewSummary
                }
                if session.activity == .ready, let coaching = session.selectedCoaching {
                    wordReview(coaching)
                }
                if let recurring = session.history.recurring {
                    Label("\(recurring.topic) · \(recurring.count) takes this session", systemImage: "repeat")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: 620)
            .padding(.horizontal, 20)
            .padding(.vertical, 16)
            .frame(maxWidth: .infinity)
        }
        .background(MVTheme.paperBackground)
        .navigationTitle(session.inDrill ? "Word Practice" : "Vocal Coach")
        .toolbarTitleDisplayMode(.inlineLarge)
        .toolbar {
            if session.inDrill {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Back to sentence", systemImage: "chevron.left") { session.returnToSentence() }
                        .labelStyle(.iconOnly)
                        .disabled(session.activity != .ready && session.activity != .synthesising)
                }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button("Audio and software credits", systemImage: "info.circle") { showingCredits = true }
                    .labelStyle(.iconOnly)
                    .disabled(recording || session.activity == .requesting)
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) { transport }
        .sheet(isPresented: $editing) {
            PromptEditSheet(draft: session.prompt.text, onSave: session.edit)
        }
        .sheet(isPresented: $showingCredits) { VocalCoachCreditsView() }
        .onChange(of: isSelected) { _, selected in
            if !selected { session.endPractice() }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background { session.endPractice() }
        }
        .onReceive(NotificationCenter.default.publisher(for: AVAudioSession.didBecomeInactiveNotification)
            .receive(on: DispatchQueue.main)) { notification in
            if let context = notification.userInfo?[AVAudioSession.deactivationContextKey] as? AVAudioSession.DeactivationContext,
               context.source == .system {
                session.interruptAudio()
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: AVAudioSession.routeChangeNotification)
            .receive(on: DispatchQueue.main)) { notification in
            if notification.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt == AVAudioSession.RouteChangeReason.oldDeviceUnavailable.rawValue {
                session.interruptAudio()
            }
        }
        .onDisappear { session.endPractice() }
    }

    @ViewBuilder
    private var modelSetup: some View {
        if !voiceModels.hasSpeechModel || !voiceModels.hasTranscriptionModel
            || voiceModels.isDownloading(.speech) || voiceModels.isDownloading {
            VStack(alignment: .leading, spacing: 12) {
                if !voiceModels.hasSpeechModel || voiceModels.isDownloading(.speech) {
                    if voiceModels.status(.speech) == .needsDownload {
                        Text("Download Kokoro to hear Emma read your prompts.")
                            .font(.callout)
                    }
                    IOSVoiceModelSetup(voiceModels: voiceModels, model: .speech)
                }
                if !voiceModels.hasTranscriptionModel || voiceModels.isDownloading {
                    Text("Add Whisper Base to match your recording to the words in the prompt.")
                        .font(.callout)
                    IOSVoiceModelSetup(voiceModels: voiceModels)
                }
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .mvEditorialCard()
        }
    }

    private var promptCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Modern British RP")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 12)
                if !session.inDrill {
                    Button("Edit prompt", systemImage: "pencil") {
                        session.interruptAudio()
                        editing = true
                    }
                    .labelStyle(.iconOnly)
                    .frame(minWidth: 44, minHeight: 44)
                    .disabled(!session.canEdit)
                }
            }

            if session.canHear {
                MobilePrompt(
                    prompt: session.prompt,
                    reference: session.reference?.contour.traces ?? [:],
                    take: reviewing ? session.latest?.contour.traces ?? [:] : [:],
                    focusWords: reviewing ? session.review.focusWords : [],
                    selection: session.selectedWord,
                    canSelect: session.activity == .ready,
                    referenceColor: referenceColor,
                    takeColor: takeColor,
                    onWord: session.selectWord
                )
            } else {
                Text(session.prompt.text).font(.system(.largeTitle, design: .serif).weight(.medium))
            }

            let reference = session.reference?.contour
            let take = reviewing ? session.latest?.contour : nil
            if reference?.traces.isEmpty == false || take?.traces.isEmpty == false {
                Divider()
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 16) { legend }
                    VStack(alignment: .leading, spacing: 8) { legend }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
                if reference?.estimated == true || take?.estimated == true {
                    Text("Approximate word timing")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .mvEditorialCard(cornerRadius: 24)
    }

    @ViewBuilder
    private var legend: some View {
        if session.reference?.contour.traces.isEmpty == false {
            Label { Text("Reference") } icon: { traceKey(referenceColor) }
                .accessibilityHint("Trace height shows relative pitch. Thickness shows relative loudness.")
        }
        if reviewing, session.latest?.contour.traces.isEmpty == false {
            Label { Text("You") } icon: { traceKey(takeColor) }
        }
        if reviewing, !session.review.focusWords.isEmpty {
            Label { Text("Practise") } icon: { traceKey(.orange) }
        }
    }

    private func traceKey(_ color: Color) -> some View {
        Capsule().fill(color).frame(width: 15, height: 3)
    }

    private var transport: some View {
        let hearing = session.playback == .reference
        return VStack(alignment: .leading, spacing: 10) {
            if recording {
                RecordingWaveform(levels: session.waveformLevels)
                    .foregroundStyle(.red.opacity(0.8))
                    .frame(height: 24)
            }
            if !session.status.isEmpty {
                Text(session.status)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .accessibilityAddTraits(.updatesFrequently)
            }
            if session.notice != nil, AVAudioApplication.shared.recordPermission == .denied,
               let settings = URL(string: UIApplication.openSettingsURLString) {
                Button("Open Settings") { openURL(settings) }
                    .font(.footnote)
            }
            let layout = typeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(spacing: 8)) : AnyLayout(HStackLayout(spacing: 10))
            layout {
                Button(action: session.toggleHear) {
                    Label(hearing ? "Stop example" : "Hear Emma",
                          systemImage: hearing ? "stop.fill" : "speaker.wave.2")
                        .frame(maxWidth: .infinity, minHeight: 34)
                }
                .buttonStyle(.bordered)
                .disabled(!hearing && (session.activity != .ready || !session.canHear
                                       || (session.reference == nil && !voiceModels.canSynthesize)))
                Button(action: session.toggleRecording) {
                    Label(recording ? "Stop" : (session.latest == nil ? "Record" : "Record again"),
                          systemImage: recording ? "stop.fill" : "mic.fill")
                        .frame(maxWidth: .infinity, minHeight: 34)
                }
                .buttonStyle(.borderedProminent)
                .tint(recording ? .red : .accentColor)
                .disabled(!session.canRecord || (session.activity != .ready && !recording))
            }
            .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
            .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: 620, alignment: .leading)
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity)
        .background(.regularMaterial)
    }

    private func takeControls(_ latest: CoachSession.Take) -> some View {
        let comparing = session.playback?.isComparison == true
        let playing = session.playback == .latest
        return VStack(alignment: .leading, spacing: 8) {
            Text("Your takes").font(.headline).accessibilityAddTraits(.isHeader)
            if !latest.contour.overall.isEmpty {
                Canvas { context, size in
                    PitchTrace.draw(latest.contour.overall, in: context, size: size, color: takeColor, width: 1.5)
                }
                .frame(height: 48)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Pitch trace for your latest take")
                .accessibilityHint("Height shows relative pitch. Thickness shows relative loudness.")
            }
            Button(playing ? "Stop latest take" : "Play latest take", systemImage: playing ? "stop.fill" : "play.fill") {
                if playing {
                    session.stopPlayback()
                } else {
                    session.replay(latest.audio, source: .latest)
                }
            }
            if let previous = session.previous {
                Button(comparing ? "Stop comparison" : "Compare takes", systemImage: comparing ? "stop.fill" : "arrow.left.arrow.right") {
                    session.compareTakes()
                }
                let playingPrevious = session.playback == .previous
                Button(playingPrevious ? "Stop previous take" : "Play previous take",
                       systemImage: playingPrevious ? "stop.fill" : "backward.end") {
                    if playingPrevious {
                        session.stopPlayback()
                    } else {
                        session.replay(previous.audio, source: .previous)
                    }
                }
            }
        }
        .buttonStyle(.bordered)
        .disabled(session.activity != .ready)
    }

    private var reviewSummary: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Practice review").font(.headline).accessibilityAddTraits(.isHeader)
            if let transcript = session.review.transcript {
                LabeledContent("Whisper heard") {
                    Text(verbatim: transcript)
                        .multilineTextAlignment(.trailing)
                }
                .font(.subheadline)
            } else if session.review.transcriptionFailed {
                Text("Whisper couldn’t transcribe this take.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            if let note = session.review.note {
                Text(note)
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            if !session.review.findings.isEmpty {
                HStack {
                    Button("Previous tip", systemImage: "chevron.left") { session.moveFinding(-1) }
                        .labelStyle(.iconOnly)
                    Text(session.findingIndex.map { "Tip \($0 + 1) of \(session.review.findings.count)" }
                         ?? "\(session.review.findings.count) tips")
                        .font(.subheadline)
                        .monospacedDigit()
                    Button("Next tip", systemImage: "chevron.right") { session.moveFinding(1) }
                        .labelStyle(.iconOnly)
                }
                .buttonStyle(.bordered)
            }
        }
    }

    private func wordReview(_ coaching: CoachSession.WordCoaching) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(verbatim: coaching.word).font(.title2.weight(.semibold))
                .accessibilityAddTraits(.isHeader)
            if let finding = coaching.finding {
                Text("\(finding.category.rawValue) · \(finding.topic)")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            if let observation = coaching.observation {
                Text(observation)
            }
            if let tip = coaching.tip { Text(tip) }
            if coaching.observation == nil && coaching.tip == nil {
                Text("Listen to the recordings to compare this word by ear.")
                    .foregroundStyle(.secondary)
            }
            if session.reference != nil, !session.inDrill, session.prompt.words.count > 1 {
                Button(coaching.drillPrompt == coaching.word ? "Practise word" : "Practise pair",
                       systemImage: "arrow.right", action: session.startWordDrill)
                    .buttonStyle(.borderedProminent)
            }
            VStack(alignment: .leading, spacing: 8) {
                if let audio = coaching.referenceAudio {
                    Button(session.playback == .referenceWord ? "Stop word" : "Hear Emma’s word", systemImage: "speaker.wave.2") {
                        session.replay(audio, source: .referenceWord)
                    }
                }
                if let audio = coaching.myAudio {
                    Button(session.playback == .myWord ? "Stop word" : "Hear my word", systemImage: "play") {
                        session.replay(audio, source: .myWord)
                    }
                }
            }
            .buttonStyle(.bordered)
        }
        .font(.callout)
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .mvEditorialCard(cornerRadius: 20)
    }
}

private struct PromptEditSheet: View {
    @State var draft: String
    let onSave: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @FocusState private var focused: Bool

    private var prompt: PracticeSentence { PracticeSentence(draft) }
    private var count: Int { prompt.words.count }
    private var canSave: Bool { CoachSession.canPractise(prompt) }

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 10) {
                TextEditor(text: $draft)
                    .font(.title2)
                    .textInputAutocapitalization(.sentences)
                    .focused($focused)
                    .accessibilityLabel("Practice prompt")
                Text("\(count) of \(CoachSession.maxWords) words")
                    .font(.footnote)
                    .foregroundStyle(count > CoachSession.maxWords ? .red : .secondary)
                if prompt.text.unicodeScalars.count > CoachSession.maxCharacters {
                    Text("Use up to \(CoachSession.maxCharacters) characters.")
                        .font(.footnote)
                        .foregroundStyle(.red)
                }
            }
            .padding(20)
            .navigationTitle("Edit prompt")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        onSave(draft)
                        dismiss()
                    }
                    .disabled(!canSave)
                }
            }
        }
        .onAppear { focused = true }
    }
}

private struct VocalCoachCreditsView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("Emma’s reference voice uses Kokoro 82M. Transcription uses Whisper Base. Both run through ModelServing on your device.")
                    Link("Kokoro voice credits", destination: URL(string: "https://huggingface.co/hexgrad/Kokoro-82M/blob/main/VOICES.md")!)
                    Text("The vowel guide uses Britfone. Vocal Coach adapts the Burg formant analysis and root solving from Phonia.")
                    ForEach(["Britfone-LICENSE", "Phonia-MIT"], id: \.self) { name in
                        if let url = Bundle.main.url(forResource: name, withExtension: "txt", subdirectory: "VocalCoachResources"),
                           let license = try? String(contentsOf: url, encoding: .utf8) {
                            Divider()
                            Text(verbatim: license).textSelection(.enabled)
                        }
                    }
                }
                .font(.callout)
                .frame(maxWidth: 620, alignment: .leading)
                .padding(20)
                .frame(maxWidth: .infinity)
            }
            .navigationTitle("Credits")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}
