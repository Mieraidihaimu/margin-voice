import MarginVoiceCore
import SwiftUI

struct MarginaliaSidebarView: View {
    @ObservedObject var appState: AppState

    var body: some View {
        VStack(spacing: 0) {
            sidebarHeader
            Divider()

            if appState.displayedNotes.isEmpty {
                emptyState
            } else {
                ScrollView {
                    LazyVStack(spacing: 12) {
                        ForEach(appState.displayedNotes) { item in
                            NoteCardView(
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
                    .padding(14)
                }
            }

            Divider()
            sidebarFooter
        }
        .frame(minWidth: 310, idealWidth: 350, maxWidth: 420)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private var sidebarHeader: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("Marginalia")
                    .font(.headline)
                Text("\(appState.anchoredNotes.count) note\(appState.anchoredNotes.count == 1 ? "" : "s")")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Toggle("Active Only", isOn: $appState.filterNotesToActiveAnchor)
                .toggleStyle(.button)
                .controlSize(.small)
                .help("Filter sidebar to notes attached to the currently selected paragraph")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }

    private var emptyState: some View {
        VStack(spacing: 10) {
            Spacer()
            Image(systemName: "waveform.badge.mic")
                .font(.system(size: 30))
                .foregroundStyle(.secondary)
            Text("No voice notes yet")
                .font(.subheadline.weight(.semibold))
            Text("Click any paragraph, then hold Option–Space (or Control–Shift–Space) to record a local WhisperKit note.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 24)
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var sidebarFooter: some View {
        HStack {
            Text(appState.whisperState.statusText)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .truncationMode(.middle)

            Spacer()

            Button {
                appState.exportMarkdownPanel()
            } label: {
                Label("Export .md", systemImage: "square.and.arrow.up")
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.small)
            .disabled(appState.currentDocument == nil)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }
}

private struct NoteCardView: View {
    let item: AnchoredNote
    let isPlaying: Bool
    let onJump: () -> Void
    let onSaveEdit: (String) -> Void
    let onTogglePlay: () -> Void
    let onDelete: () -> Void

    @State private var isEditing = false
    @State private var draftText = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Button(action: onJump) {
                    HStack(spacing: 4) {
                        Image(systemName: "arrow.turn.down.left")
                            .font(.caption2)
                        Text(locationTitle)
                            .font(.caption.weight(.semibold))
                    }
                }
                .buttonStyle(.link)

                Spacer()

                Text(item.note.createdAt, style: .time)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }

            if !item.anchor.headingPath.isEmpty {
                Text(item.anchor.headingPath)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Text("“\(item.anchor.excerpt)”")
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(2)
                .padding(.leading, 8)
                .overlay(alignment: .leading) {
                    Rectangle()
                        .fill(Color.accentColor.opacity(0.5))
                        .frame(width: 2)
                }

            if isEditing {
                TextEditor(text: $draftText)
                    .font(.body)
                    .frame(minHeight: 70)
                    .padding(4)
                    .background(Color(nsColor: .textBackgroundColor), in: RoundedRectangle(cornerRadius: 6))

                HStack {
                    Spacer()
                    Button("Cancel") {
                        isEditing = false
                    }
                    .controlSize(.small)
                    Button("Save") {
                        onSaveEdit(draftText)
                        isEditing = false
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                }
            } else {
                Text(item.note.transcript)
                    .font(.system(size: 13.5))
                    .foregroundStyle(.primary)
                    .textSelection(.enabled)
            }

            HStack(spacing: 10) {
                if item.note.audioPath != nil {
                    Button(action: onTogglePlay) {
                        Label(isPlaying ? "Stop" : "Play", systemImage: isPlaying ? "stop.fill" : "play.fill")
                            .font(.caption)
                    }
                    .buttonStyle(.borderless)
                }

                Spacer()

                Button {
                    draftText = item.note.transcript
                    isEditing.toggle()
                } label: {
                    Image(systemName: "pencil")
                        .font(.caption)
                }
                .buttonStyle(.borderless)
                .help("Edit transcript")

                Button(role: .destructive, action: onDelete) {
                    Image(systemName: "trash")
                        .font(.caption)
                }
                .buttonStyle(.borderless)
                .help("Delete note")
            }
        }
        .padding(12)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 10))
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .strokeBorder(Color.secondary.opacity(0.16), lineWidth: 1)
        )
    }

    private var locationTitle: String {
        if let page = item.anchor.pageNumber {
            return "Page \(page) · #\(item.anchor.blockIndex + 1)"
        }
        return "Paragraph #\(item.anchor.blockIndex + 1)"
    }
}
