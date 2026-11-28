import AppKit
import SwiftUI

@MainActor
public final class FloatingHUDController {
    private weak var appState: AppState?
    private var panel: NSPanel?

    public init(appState: AppState) {
        self.appState = appState
    }

    public func show() {
        guard let appState else { return }

        if panel == nil {
            let hudView = FloatingWaveformPillView(appState: appState)
            let hosting = NSHostingView(rootView: hudView)
            hosting.frame = NSRect(x: 0, y: 0, width: 410, height: 78)

            let newPanel = NSPanel(
                contentRect: NSRect(x: 0, y: 0, width: 410, height: 78),
                styleMask: [.borderless, .nonactivatingPanel],
                backing: .buffered,
                defer: false
            )
            newPanel.isFloatingPanel = true
            newPanel.level = .floating
            newPanel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
            newPanel.backgroundColor = .clear
            newPanel.isOpaque = false
            newPanel.hasShadow = true
            newPanel.ignoresMouseEvents = false
            newPanel.contentView = hosting
            panel = newPanel
        }

        positionAtBottomCenter()
        panel?.orderFrontRegardless()
    }

    public func hide() {
        panel?.orderOut(nil)
    }

    private func positionAtBottomCenter() {
        guard let panel else { return }
        let targetScreen = NSApp.keyWindow?.screen ?? NSScreen.main ?? NSScreen.screens.first
        guard let visibleFrame = targetScreen?.visibleFrame else { return }
        let x = visibleFrame.midX - panel.frame.width / 2
        let y = visibleFrame.minY + 48
        panel.setFrameOrigin(NSPoint(x: x, y: y))
    }
}

struct FloatingWaveformPillView: View {
    @ObservedObject var appState: AppState

    var body: some View {
        HStack(spacing: 14) {
            statusIndicator

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(appState.isTranscribing ? "Transcribing locally..." : "Speaking Step \(appState.currentStep?.stepNumber ?? 1)")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.primary)

                    if let step = appState.currentStep {
                        Text(step.roleBadge)
                            .font(.system(size: 10, weight: .semibold))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 1.5)
                            .background(Color.accentColor.opacity(0.15), in: Capsule())
                    }

                    if appState.isRecording {
                        Text(formattedDuration(appState.recordingDuration))
                            .font(.system(size: 11, weight: .medium, design: .monospaced))
                            .foregroundStyle(.secondary)
                    }
                }

                if let step = appState.currentStep {
                    Text(step.articulationCue)
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.tail)
                }
            }

            Spacer(minLength: 4)

            if appState.isRecording {
                waveformBars
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .frame(width: 410, height: 78)
        .background(.ultraThickMaterial, in: Capsule())
        .overlay(
            Capsule()
                .strokeBorder(
                    appState.isRecording ? Color.red.opacity(0.45) : Color.accentColor.opacity(0.45),
                    lineWidth: 1.25
                )
        )
        .shadow(color: .black.opacity(0.22), radius: 14, y: 6)
    }

    @ViewBuilder
    private var statusIndicator: some View {
        if appState.isTranscribing {
            ProgressView()
                .controlSize(.small)
                .frame(width: 22, height: 22)
        } else {
            ZStack {
                Circle()
                    .fill(Color.red.opacity(0.2))
                    .frame(width: 24, height: 24)
                Circle()
                    .fill(Color.red)
                    .frame(width: 10, height: 10)
            }
        }
    }

    private var waveformBars: some View {
        HStack(spacing: 2.5) {
            ForEach(Array(appState.waveformLevels.enumerated()), id: \.offset) { _, level in
                RoundedRectangle(cornerRadius: 1.5)
                    .fill(Color.red.opacity(0.85))
                    .frame(width: 3, height: max(4, CGFloat(level) * 28))
                    .animation(.easeOut(duration: 0.08), value: level)
            }
        }
        .frame(height: 28)
    }

    private func formattedDuration(_ interval: TimeInterval) -> String {
        let total = Int(interval.rounded(.down))
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}
