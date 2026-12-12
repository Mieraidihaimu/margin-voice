import MarginVoiceUI
import MarginVoiceCore
import SwiftUI

struct IOSFrameworkPickerView: View {
    @ObservedObject var appState: IOSAppState

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 26) {
                if appState.frameworkFilter == .all, let candidate = appState.resumeCandidate,
                   appState.frameworkSearchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    resumeBanner(candidate)
                }

                FrameworkLibrary(
                    filter: $appState.frameworkFilter,
                    query: appState.frameworkSearchText,
                    items: appState.filteredFrameworks,
                    shortcuts: appState.quickAccessFrameworks,
                    pinned: appState.pinnedFrameworkIds,
                    start: { appState.startSession(framework: $0) },
                    preview: { framework in
                        appState.previewedFramework = framework
                    },
                    pin: appState.togglePin
                )
            }
            .padding(.horizontal, 18)
            .padding(.top, 10)
            .padding(.bottom, 32)
            .frame(maxWidth: 1100)
            .frame(maxWidth: .infinity)
        }
        .background(MVTheme.paperBackground.ignoresSafeArea())
        .searchable(
            text: $appState.frameworkSearchText,
            placement: .navigationBarDrawer(displayMode: .automatic),
            prompt: "Search guides or feelings"
        )
        .sheet(item: $appState.previewedFramework) { framework in
            IOSFrameworkPreviewSheet(
                framework: framework,
                appState: appState,
                stats: appState.frameworkUsageStats[framework.id],
                onStart: {
                    appState.previewedFramework = nil
                    appState.startSession(framework: framework)
                }
            )
            .presentationDetents([.large])
            .presentationDragIndicator(.visible)
        }
    }

    private func resumeBanner(_ candidate: ResumeSessionCandidate) -> some View {
        HStack(spacing: 8) {
            Button {
                appState.openSession(id: candidate.session.id, in: .frameworks)
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: "play.circle.fill")
                        .font(.title)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Resume · Step \(candidate.currentStepNumber) of \(candidate.totalSteps)")
                            .font(.caption.weight(.semibold))
                        Text(candidate.session.title.hasPrefix(candidate.framework.name + " · ")
                             ? candidate.framework.name : candidate.session.title)
                            .font(.headline)
                            .foregroundStyle(Studio.ink)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            Button {
                withAnimation(.easeInOut(duration: 0.2)) {
                    appState.dismissResumeCandidate()
                }
            } label: {
                Image(systemName: "xmark")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(Studio.secondary)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("Dismiss resume banner")
        }
        .padding(.leading, 16)
        .padding(.trailing, 6)
        .padding(.vertical, 12)
        .studioCard(highlighted: true)
    }
}

struct IOSFrameworkPreviewSheet: View {
    @Environment(\.dismiss) private var dismiss
    let framework: ThinkingFramework
    @ObservedObject var appState: IOSAppState
    private var isPinned: Bool { appState.isPinned(framework.id) }
    let stats: FrameworkUsageStats?
    let onStart: () -> Void

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 6) {
                            Circle()
                                .fill(iosCategoryAccent(framework.category))
                                .frame(width: 6, height: 6)
                            Text(framework.category.displayName)
                                .font(.caption.weight(.medium))
                                .foregroundStyle(Studio.secondary)

                            Spacer()

                            Text("~\(framework.estimatedMinutes) min · \(framework.steps.count) steps")
                                .font(.caption)
                                .foregroundStyle(Studio.secondary)
                        }

                        Text(framework.name)
                            .font(.system(.title, design: .serif, weight: .bold))
                            .foregroundStyle(Studio.ink)
                        Text(framework.purpose)
                            .font(.body)
                            .foregroundStyle(.primary)
                            .fixedSize(horizontal: false, vertical: true)

                        if let stats, stats.completedCount > 0 {
                            Text("Completed \(stats.completedCount)×")
                                .font(.caption)
                                .foregroundStyle(Studio.secondary)
                        }
                    }

                    Divider()

                    VStack(alignment: .leading, spacing: 14) {
                        Text("Steps")
                            .font(.footnote.weight(.medium))
                            .foregroundStyle(Studio.secondary)

                        ForEach(Array(framework.steps.enumerated()), id: \.element.id) { _, step in
                            HStack(alignment: .top, spacing: 12) {
                                Text("\(step.stepNumber)")
                                    .font(.caption2.monospacedDigit().weight(.semibold))
                                    .foregroundStyle(MVTheme.accent)
                                    .frame(width: 22, height: 22)
                                    .background(MVTheme.accent.opacity(0.12), in: Circle())

                                VStack(alignment: .leading, spacing: 3) {
                                    Text(step.title)
                                        .font(.subheadline.weight(.medium))
                                        .fontDesign(.serif)

                                    if let sample = step.explorationQuestions.first {
                                        Text(sample)
                                            .font(.caption)
                                            .foregroundStyle(Studio.secondary)
                                            .fixedSize(horizontal: false, vertical: true)
                                    }
                                }
                            }
                        }
                    }
                }
                .padding(20)
            }
            .background(MVTheme.paperBackground.ignoresSafeArea())
            .navigationTitle("Preview")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        appState.togglePin(frameworkId: framework.id)
                    } label: {
                        Image(systemName: isPinned ? "pin.fill" : "pin")
                            .foregroundStyle(isPinned ? MVTheme.accent : Studio.ink)
                    }
                    .accessibilityLabel(isPinned ? "Unpin guide" : "Pin guide")
                }

                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
            .safeAreaInset(edge: .bottom) {
                VStack(spacing: 0) {
                    Divider()
                    Button {
                        onStart()
                    } label: {
                        Label("Start session", systemImage: "play.fill")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(Studio.evergreen)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 12)
                }
                .background(.ultraThinMaterial)
            }
        }
    }
}

struct IOSCompletionCheckInSheet: View {
    @Environment(\.dismiss) private var dismiss
    let detail: SessionDetail
    let onComplete: (Int?) -> Void

    @State private var postIntensity: Double = 4

    var body: some View {
        let style = detail.framework.category.checkInStyle
        return NavigationStack {
            Form {
                Section("Closure") {
                    if let pre = detail.session.intensityPre {
                        Text(style == .clarity
                             ? "Started at \(pre)/10. Where is your idea clarity right now?"
                             : "Started at \(pre)/10. Where is your intensity right now?")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    } else {
                        Text(style == .clarity
                             ? "How crisp and actionable does your idea feel after stepping through \(detail.framework.name)?"
                             : "How settled or intense do you feel after stepping through \(detail.framework.name)?")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    HStack {
                        Text("Post \(style.metricName)")
                        Spacer()
                        Text("\(Int(postIntensity))/10")
                            .monospacedDigit()
                            .bold()
                    }
                    Slider(value: $postIntensity, in: 1...10, step: 1)
                    HStack {
                        Text("1 \(style.lowAnchor)")
                        Spacer()
                        Text("5 \(style.midAnchor)")
                        Spacer()
                        Text("10 \(style.highAnchor)")
                    }
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                }

                Section {
                    Button("Complete Session") {
                        onComplete(Int(postIntensity))
                        dismiss()
                    }
                    .frame(maxWidth: .infinity, alignment: .center)
                    .fontWeight(.semibold)

                    Button("Skip & Complete") {
                        onComplete(nil)
                        dismiss()
                    }
                    .frame(maxWidth: .infinity, alignment: .center)
                }
            }
            .navigationTitle("Session Check-In")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") { dismiss() }
                }
            }
            .onAppear {
                let style = detail.framework.category.checkInStyle
                postIntensity = Double(style.defaultPostRating(fromPre: detail.session.intensityPre))
            }
        }
    }
}

struct IOSSettingsSheet: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var appState: IOSAppState

    private let availableModels = [
        "openai_whisper-tiny.en",
        "openai_whisper-base.en",
        "openai_whisper-small.en"
    ]

    var body: some View {
        NavigationStack {
            Form {
                Section("On-Device WhisperKit") {
                    Picker("Model", selection: $appState.selectedModelName) {
                        ForEach(availableModels, id: \.self) { model in
                            Text(model).tag(model)
                        }
                    }

                    LabeledContent("Status", value: appState.whisperState.statusText)

                    Button("Preload Model Now") {
                        appState.preloadWhisperModel()
                    }
                }

                Section("Audio") {
                    Toggle("Save audio clips (.wav)", isOn: $appState.saveAudioClips)
                    Toggle("Keep writing practice audio (.wav)", isOn: $appState.writingState.keepPracticeAudio)
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}

func iosCategoryAccent(_ category: FrameworkCategory) -> Color {
    Studio.color(for: category)
}
