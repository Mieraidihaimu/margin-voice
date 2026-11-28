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
                                appState.pendingFrameworkForStart = framework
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

struct IOSStartSessionSheet: View {
    @Environment(\.dismiss) private var dismiss
    let framework: ThinkingFramework
    let onBegin: (String?, Int?) -> Void

    @State private var topicTitle = ""
    @State private var includeIntensity = true
    @State private var intensity: Double = 6

    var body: some View {
        NavigationStack {
            Form {
                Section(framework.category.displayName) {
                    Text(framework.purpose)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    TextField("Optional topic (e.g., Launch stress)", text: $topicTitle)
                }

                Section("Optional Check-In") {
                    Toggle("Log starting intensity (1–10)", isOn: $includeIntensity)
                    if includeIntensity {
                        HStack {
                            Text("Intensity")
                            Spacer()
                            Text("\(Int(intensity))/10")
                                .monospacedDigit()
                                .bold()
                        }
                        Slider(value: $intensity, in: 1...10, step: 1)
                    }
                }

                Section {
                    Button("Begin Timeline") {
                        onBegin(topicTitle, includeIntensity ? Int(intensity) : nil)
                        dismiss()
                    }
                    .frame(maxWidth: .infinity, alignment: .center)
                    .fontWeight(.semibold)

                    Button("Skip Check-In & Start") {
                        onBegin(topicTitle, nil)
                        dismiss()
                    }
                    .frame(maxWidth: .infinity, alignment: .center)
                }
            }
            .navigationTitle(framework.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") { dismiss() }
                }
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
        NavigationStack {
            Form {
                Section("Closure") {
                    if let pre = detail.session.intensityPre {
                        Text("Started at \(pre)/10. Where is your intensity right now?")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    } else {
                        Text("How settled or intense do you feel after stepping through \(detail.framework.name)?")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    HStack {
                        Text("Post Intensity")
                        Spacer()
                        Text("\(Int(postIntensity))/10")
                            .monospacedDigit()
                            .bold()
                    }
                    Slider(value: $postIntensity, in: 1...10, step: 1)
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
                if let pre = detail.session.intensityPre {
                    postIntensity = Double(max(1, pre - 2))
                }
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
    case .emotionalDiscovery: return .teal
    case .structuredThinking: return .orange
    case .dailyClarity: return .purple
    }
}
