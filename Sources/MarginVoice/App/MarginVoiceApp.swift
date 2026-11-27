import AppKit
import MarginVoiceCore
import SwiftUI

final class MarginVoiceAppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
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
                .frame(minWidth: 960, minHeight: 620)
        }
        .commands {
            CommandGroup(after: .newItem) {
                Button("Open Document...") {
                    appState.openFilePanel()
                }
                .keyboardShortcut("o", modifiers: .command)

                Button("Paste Article...") {
                    appState.isPasteSheetPresented = true
                }
                .keyboardShortcut("n", modifiers: [.command, .shift])

                Divider()

                Button("Export Marginalia to Markdown...") {
                    appState.exportMarkdownPanel()
                }
                .keyboardShortcut("e", modifiers: [.command, .shift])
                .disabled(appState.currentDocument == nil)
            }

            CommandMenu("Voice") {
                Button(appState.isRecording ? "Stop Recording Note" : "Record Voice Note") {
                    appState.toggleRecording()
                }
                .keyboardShortcut("r", modifiers: [.command, .shift])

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
            librarySidebar
        } detail: {
            HStack(spacing: 0) {
                ReaderView(appState: appState)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)

                if appState.showSidebar {
                    Divider()
                    MarginaliaSidebarView(appState: appState)
                }
            }
        }
        .toolbar {
            ToolbarItemGroup(placement: .navigation) {
                Button {
                    appState.openFilePanel()
                } label: {
                    Label("Open", systemImage: "doc")
                }
                .help("Open Markdown, plain text, or PDF file")

                Button {
                    appState.isPasteSheetPresented = true
                } label: {
                    Label("Paste", systemImage: "doc.on.clipboard")
                }
                .help("Paste article text")
            }

            ToolbarItemGroup(placement: .primaryAction) {
                Button {
                    appState.toggleRecording()
                } label: {
                    Label(
                        appState.isRecording ? "Stop Note" : "Push-to-Talk",
                        systemImage: appState.isRecording ? "stop.circle.fill" : "mic.circle.fill"
                    )
                    .foregroundStyle(appState.isRecording ? Color.red : Color.primary)
                }
                .help("Toggle voice recording (or hold Option–Space / Control–Shift–Space globally)")
                .disabled(appState.isTranscribing)

                Button {
                    appState.exportMarkdownPanel()
                } label: {
                    Label("Export", systemImage: "square.and.arrow.up")
                }
                .help("Export anchored marginalia to Markdown")
                .disabled(appState.currentDocument == nil)

                Button {
                    appState.showSidebar.toggle()
                } label: {
                    Label("Marginalia", systemImage: "sidebar.right")
                }
                .help("Toggle marginalia inspector")
            }
        }
        .sheet(isPresented: $appState.isPasteSheetPresented) {
            PasteArticleSheet { title, content in
                appState.openPastedArticle(title: title, content: content)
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

    private var librarySidebar: some View {
        List(selection: Binding(
            get: { appState.currentDocument?.id },
            set: { selectedId in
                if let selectedId, let doc = appState.documents.first(where: { $0.id == selectedId }) {
                    appState.selectDocument(doc)
                }
            }
        )) {
            Section("Library") {
                ForEach(appState.documents) { doc in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(doc.title)
                            .font(.subheadline.weight(.medium))
                            .lineLimit(1)
                        Text(doc.sourceKind.rawValue.capitalized)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    .tag(doc.id)
                }
            }

            Section("Hotkeys") {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Hold Option–Space")
                        .font(.caption.weight(.semibold))
                    Text("or Control–Shift–Space")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 2)
            }
        }
        .navigationSplitViewColumnWidth(min: 200, ideal: 230, max: 280)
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
