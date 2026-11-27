import MarginVoiceCore
import SwiftUI

struct IOSMarginaliaSheet: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var appState: IOSAppState

    var body: some View {
        NavigationStack {
            Group {
                if appState.displayedNotes.isEmpty {
                    ContentUnavailableView(
                        "No Voice Marginalia",
                        systemImage: "waveform.badge.mic",
                        description: Text("Tap a paragraph and hold the microphone button to record a local WhisperKit note.")
                    )
                } else {
                    List {
                        ForEach(appState.displayedNotes) { item in
                            IOSNoteRow(
                                item: item,
                                isPlaying: appState.playingNoteId == item.note.id,
                                onJump: { appState.jumpToAnchor(item.anchor) },
                                onSaveEdit: { updated in
                                    appState.updateNote(item.note, transcript: updated)
                                },
                                onTogglePlay: { appState.togglePlayback(for: item.note) },
                                onDelete: { appState.deleteNote(item.note) }
                            )
                        }
                    }
                    .listStyle(.insetGrouped)
                }
            }
            .navigationTitle("Marginalia (\(appState.anchoredNotes.count))")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Toggle("Active", isOn: $appState.filterNotesToActiveAnchor)
                        .toggleStyle(.button)
                        .controlSize(.small)
                }

                ToolbarItemGroup(placement: .topBarTrailing) {
                    if let exportURL = appState.exportMarkdownFileURL() {
                        ShareLink(item: exportURL) {
                            Label("Export .md", systemImage: "square.and.arrow.up")
                        }
                    }

                    Button("Done") {
                        dismiss()
                    }
                }
            }
        }
    }
}

private struct IOSNoteRow: View {
    let item: AnchoredNote
    let isPlaying: Bool
    let onJump: () -> Void
    let onSaveEdit: (String) -> Void
    let onTogglePlay: () -> Void
    let onDelete: () -> Void

    @State private var isEditing = false
    @State private var draft = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Button(action: onJump) {
                    Label(locationLabel, systemImage: "arrow.turn.down.left")
                        .font(.caption.weight(.semibold))
                }
                .buttonStyle(.borderless)

                Spacer()

                Text(item.note.createdAt, style: .time)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }

            if !item.anchor.headingPath.isEmpty {
                Text(item.anchor.headingPath)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }

            Text("“\(item.anchor.excerpt)”")
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(2)
                .padding(.leading, 8)
                .overlay(alignment: .leading) {
                    Rectangle()
                        .fill(Color.accentColor.opacity(0.55))
                        .frame(width: 2)
                }

            if isEditing {
                TextEditor(text: $draft)
                    .frame(minHeight: 75)
                    .padding(6)
                    .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 8))

                HStack {
                    Spacer()
                    Button("Cancel") { isEditing = false }
                    Button("Save") {
                        onSaveEdit(draft)
                        isEditing = false
                    }
                    .buttonStyle(.borderedProminent)
                }
                .font(.caption)
            } else {
                Text(item.note.transcript)
                    .font(.body)
            }

            HStack(spacing: 16) {
                if item.note.audioPath != nil {
                    Button(action: onTogglePlay) {
                        Label(isPlaying ? "Stop" : "Play", systemImage: isPlaying ? "stop.fill" : "play.fill")
                            .font(.caption)
                    }
                    .buttonStyle(.borderless)
                }

                Spacer()

                Button {
                    draft = item.note.transcript
                    isEditing.toggle()
                } label: {
                    Image(systemName: "pencil")
                }
                .buttonStyle(.borderless)

                Button(role: .destructive, action: onDelete) {
                    Image(systemName: "trash")
                }
                .buttonStyle(.borderless)
            }
            .padding(.top, 2)
        }
        .padding(.vertical, 4)
    }

    private var locationLabel: String {
        if let page = item.anchor.pageNumber {
            return "Page \(page) · #\(item.anchor.blockIndex + 1)"
        }
        return "Paragraph #\(item.anchor.blockIndex + 1)"
    }
}
