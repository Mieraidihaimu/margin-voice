import MarginVoiceCore
import SwiftUI

struct IOSSessionTimelineView: View {
    @ObservedObject var appState: IOSAppState

    var body: some View {
        Group {
            if let detail = appState.activeDetail {
                let accent = iosCategoryAccent(detail.framework.category)
                ScrollViewReader { proxy in
                    ScrollView {
                        VStack(alignment: .leading, spacing: 0) {
                            sessionSummaryBanner(detail: detail, accent: accent)
                                .padding(.bottom, 16)

                            ForEach(Array(detail.framework.steps.enumerated()), id: \.element.id) { index, step in
                                let isActive = index == detail.session.currentStepIndex
                                let takes = detail.takes(forStepId: step.id)
                                let isCompleted = !takes.isEmpty || index < detail.session.currentStepIndex
                                let isLast = index == detail.framework.steps.count - 1

                                IOSTimelineStepRow(
                                    step: step,
                                    isActive: isActive,
                                    isCompleted: isCompleted,
                                    isLast: isLast,
                                    isExpanded: isActive || appState.expandedStepIds.contains(step.id),
                                    takes: takes,
                                    accent: accent,
                                    appState: appState,
                                    onActivate: { appState.selectStep(index: index) },
                                    onToggleExpand: { appState.toggleExpandedStep(step.id) }
                                )
                                .id(step.id)
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.top, 12)
                        .padding(.bottom, 136)
                    }
                    .onChange(of: detail.session.currentStepIndex) { _, newIdx in
                        if detail.framework.steps.indices.contains(newIdx) {
                            withAnimation(.easeInOut(duration: 0.25)) {
                                proxy.scrollTo(detail.framework.steps[newIdx].id, anchor: .center)
                            }
                        }
                    }
                }
            } else {
                ContentUnavailableView(
                    "No Active Session",
                    systemImage: "point.3.connected.trianglepath.dotted",
                    description: Text("Pick a framework in the Frameworks tab to start speaking step by step.")
                )
            }
        }
    }

    private func sessionSummaryBanner(detail: SessionDetail, accent: Color) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(detail.framework.category.displayName)
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(accent)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(accent.opacity(0.14), in: Capsule())

                if let pre = detail.session.intensityPre, let post = detail.session.intensityPost {
                    let delta = post - pre
                    Text("Shift: \(pre) → \(post)")
                        .font(.caption2.monospacedDigit().weight(.bold))
                        .foregroundStyle(delta < 0 ? .teal : .orange)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background((delta < 0 ? Color.teal : Color.orange).opacity(0.14), in: Capsule())
                } else {
                    Menu {
                        ForEach(1...10, id: \.self) { level in
                            Button("Start Intensity: \(level)/10") {
                                appState.updatePreIntensity(level)
                            }
                        }
                    } label: {
                        Text(detail.session.intensityPre.map { "Start: \($0)/10" } ?? "+ Intensity")
                            .font(.caption2.monospacedDigit().weight(.medium))
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Color.secondary.opacity(0.14), in: Capsule())
                    }
                }

                Spacer()

                if detail.session.isCompleted {
                    Button("Reopen") {
                        appState.reopenActiveSession()
                    }
                    .font(.caption.weight(.semibold))
                } else {
                    Button("Finish") {
                        appState.isCompletionCheckInPresented = true
                    }
                    .font(.caption.weight(.semibold))
                    .buttonStyle(.bordered)
                    .controlSize(.mini)
                }
            }

            Text(detail.framework.purpose)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(12)
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 12))
    }
}

private struct IOSTimelineStepRow: View {
    let step: FrameworkStepTemplate
    let isActive: Bool
    let isCompleted: Bool
    let isLast: Bool
    let isExpanded: Bool
    let takes: [VoiceTake]
    let accent: Color
    @ObservedObject var appState: IOSAppState
    let onActivate: () -> Void
    let onToggleExpand: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(spacing: 0) {
                nodeCircle
                if !isLast {
                    Rectangle()
                        .fill(isCompleted ? accent.opacity(0.45) : Color.secondary.opacity(0.22))
                        .frame(width: 2)
                        .frame(maxHeight: .infinity)
                        .padding(.vertical, 4)
                }
            }
            .frame(width: 28)

            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 6) {
                    Text(step.title)
                        .font(.headline)
                        .foregroundStyle(isActive || isCompleted ? .primary : .secondary)

                    Text(step.roleBadge)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(isActive ? accent : .secondary)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background((isActive ? accent : Color.secondary).opacity(0.14), in: Capsule())

                    Spacer()

                    if !isActive {
                        Button(isExpanded ? "Collapse" : "Focus") {
                            if isExpanded {
                                onToggleExpand()
                            } else {
                                onActivate()
                            }
                        }
                        .font(.caption2.weight(.semibold))
                        .buttonStyle(.bordered)
                        .controlSize(.mini)
                    }
                }
                .contentShape(Rectangle())
                .onTapGesture {
                    if !isActive { onToggleExpand() }
                }

                if isExpanded {
                    expandedBody
                } else if !takes.isEmpty {
                    Text(takes.map(\.editedTranscript).joined(separator: " "))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                        .onTapGesture(perform: onToggleExpand)
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 14)
                    .fill(isActive ? accent.opacity(0.08) : Color(.secondarySystemBackground))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14)
                    .strokeBorder(isActive ? accent.opacity(0.55) : Color.clear, lineWidth: 1.3)
            )
            .padding(.bottom, isLast ? 0 : 14)
        }
    }

    @ViewBuilder
    private var nodeCircle: some View {
        if isActive {
            ZStack {
                Circle()
                    .fill(accent.opacity(appState.isRecording ? 0.28 : 0.16))
                    .frame(width: 28, height: 28)
                    .scaleEffect(appState.isRecording ? 1.0 + CGFloat(appState.currentAudioLevel) * 0.4 : 1.0)
                    .animation(.easeOut(duration: 0.1), value: appState.currentAudioLevel)
                Circle()
                    .strokeBorder(accent, lineWidth: 2)
                    .frame(width: 24, height: 24)
                Text("\(step.stepNumber)")
                    .font(.caption2.bold())
                    .foregroundStyle(accent)
            }
        } else if isCompleted {
            ZStack {
                Circle()
                    .fill(accent)
                    .frame(width: 24, height: 24)
                Image(systemName: "checkmark")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(.white)
            }
        } else {
            ZStack {
                Circle()
                    .strokeBorder(Color.secondary.opacity(0.45), lineWidth: 1.5)
                    .frame(width: 24, height: 24)
                Text("\(step.stepNumber)")
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var expandedBody: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(step.explorationQuestions, id: \.self) { question in
                let isSelected = appState.selectedQuestionByStepId[step.id] == question
                Button {
                    appState.toggleQuestionSelection(question, forStepId: step.id)
                } label: {
                    HStack(alignment: .top, spacing: 8) {
                        Image(systemName: isSelected ? "largecircle.fill.circle" : "circle")
                            .font(.caption)
                            .foregroundStyle(isSelected ? accent : .secondary)
                            .padding(.top, 2)
                        Text(question)
                            .font(.subheadline)
                            .foregroundStyle(.primary)
                            .multilineTextAlignment(.leading)
                        Spacer()
                    }
                    .padding(10)
                    .background(
                        RoundedRectangle(cornerRadius: 10)
                            .fill(isSelected ? accent.opacity(0.14) : Color(.tertiarySystemBackground))
                    )
                }
                .buttonStyle(.plain)
            }

            HStack(spacing: 8) {
                Image(systemName: "quote.bubble.fill")
                    .font(.caption)
                    .foregroundStyle(accent)
                Text(step.articulationCue)
                    .font(.caption.italic())
                    .foregroundStyle(.secondary)
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(accent.opacity(0.09), in: RoundedRectangle(cornerRadius: 10))

            ForEach(takes) { take in
                IOSTakeCard(
                    take: take,
                    isPlaying: appState.playingTakeId == take.id,
                    onSaveEdit: { updated in appState.updateTakeTranscript(take, text: updated) },
                    onTogglePlay: { appState.togglePlayback(for: take) },
                    onDelete: { appState.deleteTake(take) }
                )
            }
        }
    }
}

private struct IOSTakeCard: View {
    let take: VoiceTake
    let isPlaying: Bool
    let onSaveEdit: (String) -> Void
    let onTogglePlay: () -> Void
    let onDelete: () -> Void

    @State private var isEditing = false
    @State private var draft = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(take.createdAt, style: .time)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                if take.durationSeconds > 0 {
                    Text(String(format: "%.1fs", take.durationSeconds))
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
                Spacer()
                if take.audioPath != nil {
                    Button(action: onTogglePlay) {
                        Image(systemName: isPlaying ? "stop.fill" : "play.fill")
                            .font(.caption)
                    }
                }
                Button {
                    draft = take.editedTranscript
                    isEditing.toggle()
                } label: {
                    Image(systemName: "pencil")
                        .font(.caption)
                }
                Button(role: .destructive, action: onDelete) {
                    Image(systemName: "trash")
                        .font(.caption)
                }
            }

            if isEditing {
                TextEditor(text: $draft)
                    .frame(minHeight: 70)
                    .padding(6)
                    .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: 8))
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
                Text(take.editedTranscript)
                    .font(.subheadline)
            }
        }
        .padding(10)
        .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: 10))
    }
}
