import SwiftUI

struct IOSVoiceBar: View {
    @ObservedObject var appState: IOSAppState
    @State private var isHoldingGesture = false

    var body: some View {
        VStack(spacing: 8) {
            if let toast = appState.statusToast {
                Text(toast)
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(.ultraThickMaterial, in: Capsule())
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }

            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    if appState.isTranscribing {
                        HStack(spacing: 6) {
                            ProgressView()
                                .controlSize(.small)
                            Text("Transcribing locally...")
                                .font(.caption.weight(.semibold))
                        }
                    } else if appState.isRecording {
                        HStack(spacing: 6) {
                            Circle()
                                .fill(Color.red)
                                .frame(width: 8, height: 8)
                            Text("Listening \(formattedDuration(appState.recordingDuration))")
                                .font(.caption.weight(.semibold))
                                .monospacedDigit()
                        }
                    } else {
                        Text(holdHintText)
                            .font(.caption.weight(.semibold))
                            .lineLimit(1)
                    }

                    if appState.isRecording {
                        waveformBars
                    } else if let block = appState.activeBlock {
                        Text("#\(block.index + 1): \(block.excerpt)")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }

                Spacer(minLength: 4)

                // Tap-to-toggle button for hands-free longer notes
                Button {
                    appState.toggleRecording()
                } label: {
                    Image(systemName: appState.isRecording ? "stop.fill" : "waveform")
                        .font(.system(size: 14, weight: .semibold))
                        .frame(width: 34, height: 34)
                        .background(Color.secondary.opacity(0.14), in: Circle())
                }
                .disabled(appState.isTranscribing)
                .accessibilityLabel(appState.isRecording ? "Stop recording" : "Toggle recording")

                // Tactile Hold-to-Talk mic pill
                ZStack {
                    Circle()
                        .fill(appState.isRecording ? Color.red : Color.accentColor)
                        .frame(width: 48, height: 48)
                        .scaleEffect(isHoldingGesture || appState.isRecording ? 1.08 : 1.0)
                        .animation(.spring(response: 0.2), value: appState.isRecording)

                    Image(systemName: appState.isRecording ? "mic.fill" : "mic")
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(.white)
                }
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { _ in
                            guard !isHoldingGesture, !appState.isTranscribing else { return }
                            isHoldingGesture = true
                            if !appState.isRecording {
                                appState.beginPushToTalk()
                            }
                        }
                        .onEnded { _ in
                            guard isHoldingGesture else { return }
                            isHoldingGesture = false
                            if appState.isRecording {
                                appState.endPushToTalk()
                            }
                        }
                )
                .accessibilityLabel("Hold to record voice note")
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(.ultraThickMaterial, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .strokeBorder(
                        appState.isRecording ? Color.red.opacity(0.55) : Color.primary.opacity(0.12),
                        lineWidth: 1.2
                    )
            )
            .shadow(color: .black.opacity(0.16), radius: 14, y: 6)
            .padding(.horizontal, 14)
            .padding(.bottom, 8)
        }
    }

    private var holdHintText: String {
        appState.currentDocument == nil ? "Open an article" : "Hold mic to speak note"
    }

    private var waveformBars: some View {
        HStack(spacing: 2.5) {
            ForEach(Array(appState.waveformLevels.enumerated()), id: \.offset) { _, level in
                RoundedRectangle(cornerRadius: 1.5)
                    .fill(Color.red)
                    .frame(width: 3, height: max(4, CGFloat(level) * 20))
                    .animation(.easeOut(duration: 0.08), value: level)
            }
        }
        .frame(height: 20)
    }

    private func formattedDuration(_ interval: TimeInterval) -> String {
        let total = Int(interval.rounded(.down))
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}
