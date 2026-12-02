import MarginVoiceCore
import SwiftUI

struct IOSFrameworkPickerView: View {
    @ObservedObject var appState: IOSAppState

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                ForEach(FrameworkCategory.allCases) { category in
                    let items = FrameworkCatalog.frameworks(in: category)
                    let accent = iosCategoryAccent(category)

                    VStack(alignment: .leading, spacing: 10) {
                        Label(category.displayName, systemImage: category.systemImage)
                            .font(.headline)
                            .foregroundStyle(accent)

                        ForEach(items) { framework in
                            Button {
                                appState.startSession(framework: framework)
                            } label: {
                                VStack(alignment: .leading, spacing: 8) {
                                    HStack {
                                        Image(systemName: framework.iconName)
                                            .foregroundStyle(accent)
                                        Text(framework.name)
                                            .font(.subheadline.weight(.semibold))
                                            .foregroundStyle(.primary)
                                        Spacer()
                                        Text("\(framework.steps.count) steps")
                                            .font(.caption2)
                                            .foregroundStyle(.secondary)
                                    }

                                    Text(framework.purpose)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                        .multilineTextAlignment(.leading)

                                    ScrollView(.horizontal, showsIndicators: false) {
                                        HStack(spacing: 6) {
                                            ForEach(framework.steps) { step in
                                                Text("\(step.stepNumber). \(step.roleBadge)")
                                                    .font(.caption2)
                                                    .padding(.horizontal, 7)
                                                    .padding(.vertical, 2)
                                                    .background(accent.opacity(0.12), in: Capsule())
                                                    .foregroundStyle(accent)
                                            }
                                        }
                                    }
                                }
                                .padding(14)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 14))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .padding(16)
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
    switch category {
    case .worryManagement: return .indigo
    case .stressReset: return .green
    case .emotionalDiscovery: return .teal
    case .structuredThinking: return .orange
    case .ideaExploration: return .pink
    case .dailyClarity: return .purple
    }
}
