import MarginVoiceCore
import SwiftUI

struct IOSLibrarySheet: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var appState: IOSAppState

    var body: some View {
        NavigationStack {
            List {
                Section("Actions") {
                    Button {
                        dismiss()
                        appState.isFileImporterPresented = true
                    } label: {
                        Label("Import Markdown, Text, or PDF", systemImage: "folder")
                    }

                    Button {
                        dismiss()
                        appState.isPasteSheetPresented = true
                    } label: {
                        Label("Paste Article", systemImage: "doc.on.clipboard")
                    }

                    Button {
                        appState.loadSampleArticle()
                        dismiss()
                    } label: {
                        Label("Load Sample Article", systemImage: "sparkles")
                    }
                }

                Section("Documents") {
                    ForEach(appState.documents) { doc in
                        Button {
                            appState.selectDocument(doc)
                            dismiss()
                        } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(doc.title)
                                        .font(.body)
                                        .foregroundStyle(.primary)
                                        .lineLimit(1)
                                    Text(doc.sourceKind.rawValue.capitalized)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                if appState.currentDocument?.id == doc.id {
                                    Image(systemName: "checkmark")
                                        .foregroundStyle(Color.accentColor)
                                }
                            }
                        }
                    }
                    .onDelete { offsets in
                        for index in offsets {
                            appState.deleteDocument(appState.documents[index])
                        }
                    }
                }
            }
            .navigationTitle("Library")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}

struct IOSPasteArticleSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var title = ""
    @State private var content = ""

    let onImport: (String, String) -> Void

    var body: some View {
        NavigationStack {
            Form {
                Section("Title (Optional)") {
                    TextField("Inferred from first # heading", text: $title)
                }
                Section("Markdown or Plain Text") {
                    TextEditor(text: $content)
                        .frame(minHeight: 240)
                }
            }
            .navigationTitle("Paste Article")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Open") {
                        onImport(title, content)
                        dismiss()
                    }
                    .disabled(content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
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
