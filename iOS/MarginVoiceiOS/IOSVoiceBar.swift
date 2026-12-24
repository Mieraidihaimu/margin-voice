import MarginVoiceUI
import SwiftUI

struct IOSVoiceBar: View {
    @ObservedObject var appState: IOSAppState
    @ObservedObject var voiceModels: IOSVoiceModels
    @GestureState private var microphonePressed = false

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
                } else {
                    if appState.isRecording {
                        recordingMeter
                    } else {
                        previousStepButton
                        writeButton
                    }

                    if voiceModels.hasTranscriptionModel || appState.isRecording {
                        microphoneButton
                        if !appState.isRecording {
                            handsFreeButton
                        }
                    } else {
                        Button {
                            appState.isSettingsPresented = true
                        } label: {
                            Image(systemName: "mic.badge.plus")
                                .font(.system(size: 16, weight: .medium))
                                .frame(width: 44, height: 44)
                                .background(MVTheme.subtleSurface, in: Circle())
                        }
                        .accessibilityLabel("Set up voice transcription")
                    }

                    if !appState.isRecording {
                        nextStepButton
                    }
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
        .onChange(of: microphonePressed) { _, pressed in
            if pressed, !appState.isRecording {
                appState.beginPushToTalk()
            } else {
                appState.endPushToTalk()
            }
        }
    }

    private var microphoneButton: some View {
        Image(systemName: appState.isRecording ? "stop.fill" : "mic.fill")
            .font(.system(size: 16, weight: .semibold))
            .foregroundStyle(appState.isRecording ? Color.white : Color.primary)
            .frame(width: 44, height: 44)
            .background(appState.isRecording ? Color.red : MVTheme.subtleSurface, in: Circle())
            .scaleEffect(microphonePressed ? 1.1 : 1)
            .animation(.spring(response: 0.2), value: microphonePressed)
            .contentShape(Circle())
            .gesture(
                DragGesture(minimumDistance: 0).updating($microphonePressed) { _, pressed, _ in
                    pressed = true
                }
            )
            .disabled(!appState.isRecording && (appState.activeDetail == nil || !voiceModels.canStartRecording))
            .accessibilityElement()
            .accessibilityLabel(appState.isRecording ? "Stop recording" : "Hold to speak")
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { appState.toggleRecording() }
    }

    private var handsFreeButton: some View {
        Button {
            appState.toggleRecording()
        } label: {
            roundIcon("waveform")
        }
        .disabled(appState.activeDetail == nil || !voiceModels.canStartRecording)
        .accessibilityLabel("Hands-free recording")
    }

    private var previousStepButton: some View {
        Button {
            appState.previousStep()
        } label: {
            roundIcon("chevron.left")
        }
        .disabled((appState.activeDetail?.session.currentStepIndex ?? 0) == 0)
        .accessibilityLabel("Previous step")
    }

    private var nextStepButton: some View {
        let detail = appState.activeDetail
        let isLast = detail.map { $0.session.currentStepIndex >= $0.framework.steps.count - 1 } ?? false
        return Button {
            appState.nextStep()
        } label: {
            roundIcon(isLast ? "checkmark" : "chevron.right")
        }
        .disabled(detail == nil)
        .accessibilityLabel(isLast ? "Finish session" : "Next step")
    }

    private func roundIcon(_ symbol: String) -> some View {
        Image(systemName: symbol)
            .font(.system(size: 15, weight: .semibold))
            .frame(width: 38, height: 38)
            .background(MVTheme.subtleSurface, in: Circle())
            .frame(minWidth: 44, minHeight: 44)
            .contentShape(Circle())
    }

    private var writeButton: some View {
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
    }

    private var recordingMeter: some View {
        let seconds = Int(appState.recordingDuration.rounded(.down))
        return HStack(spacing: 12) {
            Circle()
                .fill(Color.red)
                .frame(width: 8, height: 8)
                .accessibilityHidden(true)
            Text(String(format: "%d:%02d", seconds / 60, seconds % 60))
                .font(.subheadline.weight(.medium).monospacedDigit())

            RecordingWaveform(levels: appState.waveformLevels)
                .foregroundStyle(.red)
                .frame(height: 24)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 48)
    }
}
