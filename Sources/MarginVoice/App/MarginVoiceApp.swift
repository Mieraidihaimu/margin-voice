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
        .commands {
            CommandGroup(after: .newItem) {
                Button("Choose Framework...") {
                    appState.destination = .frameworks
                }
                .keyboardShortcut("n", modifiers: .command)

                Button("Writing Practice") {
                    appState.destination = .writing
                }
                .keyboardShortcut("w", modifiers: [.command, .shift])

                Button("Reading Speed") {
                    appState.destination = .reading
                }
                .keyboardShortcut("g", modifiers: [.command, .shift])

                Button("Longitudinal Timeline") {
                    appState.destination = .history
                }
                .keyboardShortcut("t", modifiers: [.command, .shift])

                Divider()

                Button("Export Active Session to Markdown...") {
                    appState.exportActiveSessionMarkdown()
                }
                .keyboardShortcut("e", modifiers: [.command, .shift])
                .disabled(appState.activeDetail == nil)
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
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                Button {
                    appState.toggleRecording()
                } label: {
                    Label(
                        appState.isRecording ? "Stop Speaking" : "Push-to-Talk",
                        systemImage: appState.isRecording ? "stop.circle.fill" : "mic.circle.fill"
                    )
                    .foregroundStyle(appState.isRecording ? Color.red : Color.primary)
                }
                .help("Toggle voice capture on active step (or hold Option–Space / Control–Shift–Space globally)")
                .disabled(appState.isTranscribing || appState.activeDetail == nil)

                Button {
                    appState.exportActiveSessionMarkdown()
                } label: {
                    Label("Export", systemImage: "square.and.arrow.up")
                }
                .help("Export session timeline to Markdown")
                .disabled(appState.activeDetail == nil)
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
            Section("Workspace") {
                Label("Frameworks", systemImage: "square.grid.2x2")
                    .tag(MacNavigationDestination.frameworks)
                HStack {
                    Label("Writing Practice", systemImage: "text.quote")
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
                Label("Reading Speed", systemImage: "gauge.with.dots.needle.67percent")
                    .tag(MacNavigationDestination.reading)
                Label("History & Shifts", systemImage: "chart.xyaxis.line")
                    .tag(MacNavigationDestination.history)
            }

            Section("Recent Sessions") {
                ForEach(appState.timelineSummaries) { summary in
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(summary.session.title)
                                .font(.subheadline.weight(.medium))
                                .lineLimit(1)
                            HStack(spacing: 6) {
                                Text(summary.session.frameworkName)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                                if let pre = summary.session.intensityPre, let post = summary.session.intensityPost {
                                    let improved = summary.session.category.checkInStyle.isPositiveShift(pre: pre, post: post)
                                    Text("\(pre)→\(post)")
                                        .font(.caption2.monospacedDigit().weight(.bold))
                                        .foregroundStyle(improved ? .teal : .orange)
                                }
                            }
                        }
                        Spacer()
                    }
                    .tag(MacNavigationDestination.session(summary.session.id))
                    .contextMenu {
                        Button("Delete Session", role: .destructive) {
                            appState.deleteSession(id: summary.session.id)
                        }
                    }
                }
            }

            Section("On-Device Voice") {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Hold Option–Space")
                        .font(.caption.weight(.semibold))
                    Text("or Control–Shift–Space")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Text(appState.whisperState.statusText)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .padding(.top, 2)
                }
                .padding(.vertical, 2)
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
        }
        .padding(20)
        .frame(width: 460)
    }
}
