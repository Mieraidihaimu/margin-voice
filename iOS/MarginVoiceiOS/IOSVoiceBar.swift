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

            HStack(spacing: 8) {
                Button {
                    appState.previousStep()
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 15, weight: .semibold))
                        .frame(width: 36, height: 36)
                        .background(Color.secondary.opacity(0.14), in: Circle())
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Circle())
                }
                .disabled((appState.activeDetail?.session.currentStepIndex ?? 0) == 0 || appState.isRecording)

                VStack(alignment: .leading, spacing: 2) {
                    if appState.isTranscribing {
                        HStack(spacing: 6) {
                            ProgressView()
                                .controlSize(.small)
                            Text("Transcribing...")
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
                    } else if let step = appState.currentStep {
                        Text("Step \(step.stepNumber): \(step.title)")
                            .font(.caption.weight(.semibold))
                            .lineLimit(1)
                    } else {
                        Text("Pick a framework")
                            .font(.caption.weight(.semibold))
                    }

                    if appState.isRecording {
                        waveformBars
                    } else if let step = appState.currentStep {
                        Text(step.articulationCue)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }

                Spacer(minLength: 4)

                // Write text-only note button
                Button {
                    appState.startComposingTextNote()
                } label: {
                    Image(systemName: "square.and.pencil")
                        .font(.system(size: 14, weight: .semibold))
                        .frame(width: 36, height: 36)
                        .background(Color.secondary.opacity(0.14), in: Circle())
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Circle())
                }
                .disabled(appState.isRecording || appState.isTranscribing || appState.activeDetail == nil)
                .accessibilityLabel("Write text note")

                // Tap-to-toggle hands-free button
                Button {
                    appState.toggleRecording()
                } label: {
                    Image(systemName: appState.isRecording ? "stop.fill" : "waveform")
                        .font(.system(size: 14, weight: .semibold))
                        .frame(width: 36, height: 36)
                        .background(Color.secondary.opacity(0.14), in: Circle())
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Circle())
                }
                .disabled(appState.isTranscribing || appState.activeDetail == nil)

                // Hold-to-Speak mic pill
                ZStack {
                    Circle()
                        .fill(appState.isRecording ? Color.red : Color.accentColor)
                        .frame(width: 48, height: 48)
                        .scaleEffect(isHoldingGesture || appState.isRecording ? 1.08 : 1.0)
                        .animation(.spring(response: 0.2), value: appState.isRecording)

                    Image(systemName: appState.isRecording ? "mic.fill" : "mic")
                        .font(.system(size: 19, weight: .semibold))
                        .foregroundStyle(.white)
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

                Button {
                    appState.nextStep()
                } label: {
                    Image(systemName: isLastStep ? "checkmark" : "chevron.right")
                        .font(.system(size: 15, weight: .semibold))
                        .frame(width: 36, height: 36)
                        .background(Color.secondary.opacity(0.14), in: Circle())
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Circle())
                }
                .disabled(appState.activeDetail == nil || appState.isRecording)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .background(.ultraThickMaterial, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .strokeBorder(
                        appState.isRecording ? Color.red.opacity(0.55) : Color.primary.opacity(0.12),
                        lineWidth: 1.2
                    )
            )
            .shadow(color: .black.opacity(0.16), radius: 14, y: 6)
            .padding(.horizontal, 12)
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
