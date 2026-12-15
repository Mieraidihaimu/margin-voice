import MarginVoiceUI
import AppKit
import MarginVoiceCore
import SwiftUI

final class MarginVoiceAppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        if let iconURL = Bundle.module.url(forResource: "AppIcon", withExtension: "png"),
           let iconImage = NSImage(contentsOf: iconURL) {
            NSApp.applicationIconImage = iconImage
        }
        NSApp.activate(ignoringOtherApps: true)
    }
}

@main
struct MarginVoiceApp: App {
    @NSApplicationDelegateAdaptor(MarginVoiceAppDelegate.self) private var appDelegate
    @StateObject private var appState = AppState()

    var body: some Scene {
        WindowGroup("MarginVoice") {
            MainContentView(appState: appState)
                .frame(minWidth: 980, minHeight: 640)
        }
        .defaultSize(width: 1240, height: 820)
        .commands {
            CommandGroup(after: .newItem) {
                Button("Decompress Frameworks") {
                    appState.destination = .frameworks
                }
                .keyboardShortcut("n", modifiers: .command)

                Button("Articulate") {
                    appState.destination = .writing
                }
                .keyboardShortcut("w", modifiers: [.command, .shift])

                Button("Read") {
                    appState.destination = .reading
                }
                .keyboardShortcut("g", modifiers: [.command, .shift])

                Button("Journal") {
                    appState.destination = .history
                }
                .keyboardShortcut("t", modifiers: [.command, .shift])

                Divider()

                Button("Export Active Session to Markdown...") {
                    appState.exportActiveSessionMarkdown()
                }
                .keyboardShortcut("e", modifiers: [.command, .shift])
                .disabled(appState.activeDetail == nil)

                Button("Export Journal & Progress…") {
                    appState.exportJournalMarkdown()
                }
            }

            CommandMenu("Voice") {
                Button(appState.isRecording ? "Stop Speaking" : "Speak Active Step") {
                    appState.toggleRecording()
                }
                .keyboardShortcut("r", modifiers: [.command, .shift])
                .disabled(appState.activeDetail == nil)

                Button("Preload WhisperKit Model") {
                    appState.preloadWhisperModel()
                }

                Divider()

                Toggle("Save Audio Clips", isOn: $appState.saveAudioClips)
            }
        }

        Settings {
            SettingsView(appState: appState)
        }
    }
}

struct MainContentView: View {
    @ObservedObject var appState: AppState

    var body: some View {
        NavigationSplitView {
            sidebar
        } detail: {
            switch appState.destination {
            case .frameworks:
                FrameworkPickerView(appState: appState)
            case .writing:
                WritingPracticeView(
                    practiceState: appState.writingState,
                    whisperState: appState.whisperState
                )
            case .reading:
                ReadingPracticeView(
                    readingState: appState.readingState,
                    whisperState: appState.whisperState
                )
            case .history:
                LongitudinalTimelineView(appState: appState)
            case .session(let id):
                if appState.activeDetail?.session.id != id {
                    ProgressView()
                        .onAppear { appState.openSession(id: id) }
                } else {
                    SessionTimelineView(appState: appState)
                }
            }
        }
        .tint(Studio.accent)
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                if case .session = appState.destination {
                    Button {
                        appState.toggleRecording()
                    } label: {
                        Label(
                            appState.isRecording ? "Stop Dictating" : "Dictate",
                            systemImage: appState.isRecording ? "stop.circle.fill" : "mic.circle"
                        )
                        .foregroundStyle(appState.isRecording ? Color.red : Color.primary)
                    }
                    .help("Optional voice dictation on active step (or hold Option–Space / Control–Shift–Space)")
                    .disabled(appState.isTranscribing || appState.activeDetail == nil)

                    Button {
                        appState.exportActiveSessionMarkdown()
                    } label: {
                        Label("Export", systemImage: "square.and.arrow.up")
                    }
                    .help("Export session timeline to Markdown")
                    .disabled(appState.activeDetail == nil)
                } else if appState.destination == .history {
                    Button {
                        appState.exportJournalMarkdown()
                    } label: {
                        Label("Export Journal & Progress", systemImage: "square.and.arrow.up")
                    }
                    .help("Save the full journal and progress as Markdown")
                }
            }
        }
        .alert(
            "MarginVoice",
            isPresented: Binding(
                get: { appState.errorMessage != nil },
                set: { if !$0 { appState.errorMessage = nil } }
            )
        ) {
            Button("OK", role: .cancel) {
                appState.errorMessage = nil
            }
        } message: {
            Text(appState.errorMessage ?? "")
        }
    }

    private func sidebarLabel(_ title: String, _ icon: String, _ destination: MacNavigationDestination) -> some View {
        Label {
            Text(title)
        } icon: {
            Image(systemName: icon)
                .foregroundStyle(appState.destination == destination ? Color.white : Studio.accent)
        }
    }

    private var sidebar: some View {
        List(selection: Binding<MacNavigationDestination?>(
            get: { appState.destination },
            set: { newValue in
                guard let newValue else { return }
                if case .session(let id) = newValue {
                    appState.openSession(id: id)
                } else {
                    appState.destination = newValue
                }
            }
        )) {
            Section("Practice") {
                sidebarLabel("Decompress", "wind", .frameworks)
                    .tag(MacNavigationDestination.frameworks)
                HStack {
                    sidebarLabel("Articulate", "text.alignleft", .writing)
                    Spacer()
                    if appState.writingState.overview.dueCount > 0 {
                        Text("\(appState.writingState.overview.dueCount)")
                            .font(.caption2.weight(.bold))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Color.accentColor.opacity(0.18), in: Capsule())
                            .foregroundStyle(Color.accentColor)
                    }
                }
                .tag(MacNavigationDestination.writing)
                sidebarLabel("Read", "book", .reading)
                    .tag(MacNavigationDestination.reading)
                sidebarLabel("Journal", "text.book.closed", .history)
                    .tag(MacNavigationDestination.history)
            }

            .listRowInsets(EdgeInsets(top: 7, leading: 8, bottom: 7, trailing: 8))

            Section("Recent reflections") {
                ForEach(appState.timelineSummaries) { summary in
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(summary.session.title)
                                .font(.body.weight(.medium))
                                .lineLimit(1)
                            HStack(spacing: 6) {
                                Text(summary.session.frameworkName)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                                if let pre = summary.session.intensityPre, let post = summary.session.intensityPost {
                                    let style = summary.session.category.checkInStyle
                                    let improved = style.isPositiveShift(pre: pre, post: post)
                                    Text("\(pre)→\(post)")
                                        .font(.caption2.monospacedDigit().weight(.bold))
                                        .foregroundStyle(improved ? .teal : .orange)
                                        .help("\(style.metricName) · \(pre) → \(post)")
                                        .accessibilityLabel("\(style.metricName), \(pre) to \(post)")
                                }
                            }
                        }
                        Spacer()
                    }
                    .padding(.vertical, 5)
                    .tag(MacNavigationDestination.session(summary.session.id))
                    .contextMenu {
                        Button("Delete Session", role: .destructive) {
                            appState.deleteSession(id: summary.session.id)
                        }
                    }
                }
            }
        }
        .navigationSplitViewColumnWidth(min: 220, ideal: 250, max: 300)
    }
}

struct SettingsView: View {
    @ObservedObject var appState: AppState

    private let availableModels = [
        "openai_whisper-tiny.en",
        "openai_whisper-base.en",
        "openai_whisper-small.en"
    ]

    var body: some View {
        Form {
            Picker("WhisperKit Model", selection: $appState.selectedModelName) {
                ForEach(availableModels, id: \.self) { model in
                    Text(model).tag(model)
                }
            }

            Toggle("Save recorded audio clips (.wav)", isOn: $appState.saveAudioClips)

            Toggle("Keep writing practice audio (.wav)", isOn: $appState.writingState.keepPracticeAudio)

            HStack {
                Text("Status:")
                Text(appState.whisperState.statusText)
                    .foregroundStyle(.secondary)
                Spacer()
                Button("Load Model") {
                    appState.preloadWhisperModel()
                }
            }

            Text("Optional voice shortcut: hold Option–Space or Control–Shift–Space while in a reflection step.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(20)
        .frame(width: 460)
    }
}
