import MarginVoiceUI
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

            HStack(spacing: 7) {
                if appState.isTranscribing {
                    HStack(spacing: 10) {
                        ProgressView()
                            .controlSize(.small)
                        Text("Transcribing…")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(.secondary)
                    }
                    .frame(height: 48)
                    .padding(.horizontal, 12)
                } else if appState.isRecording {
                    HStack(spacing: 12) {
                        Circle()
                            .fill(Color.red)
                            .frame(width: 8, height: 8)
                        Text(formattedDuration(appState.recordingDuration))
                            .font(.subheadline.weight(.medium).monospacedDigit())
                        waveformBars
                        Spacer(minLength: 4)
                        Button {
                            appState.toggleRecording()
                        } label: {
                            Image(systemName: "stop.fill")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(.white)
                                .frame(width: 44, height: 44)
                                .background(Color.red, in: Circle())
                        }
                    }
                    .frame(height: 48)
                } else {
                    Button {
                        appState.previousStep()
                    } label: {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 15, weight: .semibold))
                            .frame(width: 38, height: 38)
                            .background(MVTheme.subtleSurface, in: Circle())
                            .frame(minWidth: 44, minHeight: 44)
                            .contentShape(Circle())
                    }
                    .accessibilityLabel("Previous step")
                    .disabled((appState.activeDetail?.session.currentStepIndex ?? 0) == 0)

                    // Primary Write note pill
                    Button {
                        appState.startComposingTextNote()
                    } label: {
                        ViewThatFits(in: .horizontal) {
                            Label("Write", systemImage: "square.and.pencil").fixedSize()
                            Image(systemName: "square.and.pencil")
                        }
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                            .padding(.horizontal, 12)
                            .frame(minWidth: 44, minHeight: 44)
                            .background(Studio.evergreen, in: Capsule())
                    }
                    .disabled(appState.activeDetail == nil)
                    .accessibilityLabel("Write note")

                    // Optional Hold-to-Speak mic button
                    ZStack {
                        Circle()
                            .fill(MVTheme.subtleSurface)
                            .frame(width: 44, height: 44)
                            .scaleEffect(isHoldingGesture ? 1.1 : 1.0)
                            .animation(.spring(response: 0.2), value: isHoldingGesture)

                        Image(systemName: "mic.fill")
                            .font(.system(size: 16, weight: .medium))
                            .foregroundStyle(isHoldingGesture ? MVTheme.accent : .primary)
                    }
                    .contentShape(Circle())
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
                    .disabled(appState.activeDetail == nil)
                    .accessibilityElement()
                    .accessibilityLabel("Hold to speak")
                    .accessibilityAddTraits(.isButton)
                    .accessibilityAction { appState.toggleRecording() }

                    // Tap-to-toggle hands-free button
                    Button {
                        appState.toggleRecording()
                    } label: {
                        Image(systemName: "waveform")
                            .font(.system(size: 15, weight: .medium))
                            .frame(width: 38, height: 38)
                            .background(MVTheme.subtleSurface, in: Circle())
                            .frame(minWidth: 44, minHeight: 44)
                            .contentShape(Circle())
                    }
                    .disabled(appState.activeDetail == nil)
                    .accessibilityLabel("Hands-free recording")

                    Button {
                        appState.nextStep()
                    } label: {
                        Image(systemName: isLastStep ? "checkmark" : "chevron.right")
                            .font(.system(size: 15, weight: .semibold))
                            .frame(width: 38, height: 38)
                            .background(MVTheme.subtleSurface, in: Circle())
                            .frame(minWidth: 44, minHeight: 44)
                            .contentShape(Circle())
                    }
                    .disabled(appState.activeDetail == nil)
                    .accessibilityLabel(isLastStep ? "Finish session" : "Next step")
                }
            }
            .padding(.horizontal, 9)
            .padding(.vertical, 8)
            .background(.ultraThickMaterial, in: Capsule())
            .overlay(
                Capsule()
                    .strokeBorder(
                        appState.isRecording ? Color.red.opacity(0.45) : MVTheme.hairlineBorder,
                        lineWidth: 1
                    )
            )
            .shadow(color: .black.opacity(0.10), radius: 14, y: 6)
            .padding(.horizontal, 10)
            .padding(.bottom, 8)
        }
    }

    private var isLastStep: Bool {
        guard let detail = appState.activeDetail else { return false }
        return detail.session.currentStepIndex >= detail.framework.steps.count - 1
    }

    private var waveformBars: some View {
        HStack(spacing: 2.5) {
            ForEach(Array(appState.waveformLevels.enumerated()), id: \.offset) { _, level in
                RoundedRectangle(cornerRadius: 1.5)
                    .fill(Color.red)
                    .frame(width: 3, height: max(4, CGFloat(level) * 18))
                    .animation(.easeOut(duration: 0.08), value: level)
            }
        }
        .frame(height: 18)
    }

    private func formattedDuration(_ interval: TimeInterval) -> String {
        let total = Int(interval.rounded(.down))
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}
