import MarginVoiceCore
import SwiftUI
import UIKit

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
                                    isExpanded: appState.isStepExpanded(
                                        stepId: step.id,
                                        isActive: isActive,
                                        hasTakes: !takes.isEmpty
                                    ),
                                    takes: takes,
                                    accent: accent,
                                    appState: appState,
                                    onActivate: { appState.selectStep(index: index) },
                                    onToggleExpand: {
                                        appState.toggleExpandedStep(step.id, hasTakes: !takes.isEmpty)
                                    }
                                )
                                .id(step.id)
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.top, 12)
                        .padding(.bottom, appState.isEditingTake ? 24 : 136)
                    }
                    .scrollDismissesKeyboard(.interactively)
                    .onChange(of: detail.session.currentStepIndex) { _, newIdx in
                        if detail.framework.steps.indices.contains(newIdx) {
                            withAnimation(.easeInOut(duration: 0.25)) {
                                proxy.scrollTo(detail.framework.steps[newIdx].id, anchor: .center)
                            }
                        }
                    }
                    .onChange(of: appState.editingTakeId) { _, takeId in
                        if let takeId {
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
                                withAnimation(.easeInOut(duration: 0.25)) {
                                    proxy.scrollTo(takeId, anchor: .center)
                                }
                            }
                        }
                    }
                    .onChange(of: appState.composingTextStepId) { _, stepId in
                        if let stepId {
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
                                withAnimation(.easeInOut(duration: 0.25)) {
                                    proxy.scrollTo("\(stepId)-composer", anchor: .center)
                                }
                            }
                        }
                    }
                    .toolbar {
                        ToolbarItemGroup(placement: .keyboard) {
                            Spacer()
                            Button("Hide Keyboard") {
                                UIApplication.shared.sendAction(
                                    #selector(UIResponder.resignFirstResponder),
                                    to: nil,
                                    from: nil,
                                    for: nil
                                )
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

                let style = detail.framework.category.checkInStyle
                if let pre = detail.session.intensityPre, let post = detail.session.intensityPost {
                    let improved = style.isPositiveShift(pre: pre, post: post)
                    Text("Shift: \(pre) → \(post)")
                        .font(.caption2.monospacedDigit().weight(.bold))
                        .foregroundStyle(improved ? .teal : .orange)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background((improved ? Color.teal : Color.orange).opacity(0.14), in: Capsule())
                } else {
                    Menu {
                        ForEach(1...10, id: \.self) { level in
                            Button("Start \(style.metricName): \(level)/10") {
                                appState.updatePreIntensity(level)
                            }
                        }
                    } label: {
                        Text(detail.session.intensityPre.map { "Start: \($0)/10" } ?? "+ \(style.metricName)")
                            .font(.caption.monospacedDigit().weight(.medium))
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 10)
                            .frame(minHeight: 44)
                            .background(Color.secondary.opacity(0.14), in: Capsule())
                            .contentShape(Rectangle())
                    }
                }

                Spacer()

                if detail.session.isCompleted {
                    Button {
                        appState.reopenActiveSession()
                    } label: {
                        Text("Reopen")
                            .font(.subheadline.weight(.semibold))
                            .padding(.horizontal, 10)
                            .frame(minHeight: 44)
                            .contentShape(Rectangle())
                    }
                } else {
                    Button {
                        appState.isCompletionCheckInPresented = true
                    } label: {
                        Text("Finish")
                            .font(.subheadline.weight(.semibold))
                            .padding(.horizontal, 14)
                            .frame(minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.bordered)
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
                        Button {
                            if isExpanded {
                                onToggleExpand()
                            } else {
                                onActivate()
                            }
                        } label: {
                            Text(isExpanded ? "Collapse" : "Focus")
                                .font(.caption.weight(.semibold))
                                .padding(.horizontal, 12)
                                .frame(minWidth: 44, minHeight: 44)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.bordered)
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
        let isComposingHere = appState.composingTextStepId == step.id
        let promptsVisible = takes.isEmpty || appState.expandedPromptStepIds.contains(step.id)

        return VStack(alignment: .leading, spacing: 12) {
            if !takes.isEmpty {
                notesSectionHeader

                ForEach(takes) { take in
                    IOSTakeCard(
                        take: take,
                        accent: accent,
                        isPlaying: appState.playingTakeId == take.id,
                        activeEditingTakeId: $appState.editingTakeId,
                        onSaveEdit: { updated in appState.updateTakeTranscript(take, text: updated) },
                        onTogglePlay: { appState.togglePlayback(for: take) },
                        onDelete: { appState.deleteTake(take) }
                    )
                    .id(take.id)
                }
            }

            if isComposingHere {
                IOSTextNoteComposer(
                    accent: accent,
                    selectedQuestion: appState.selectedQuestionByStepId[step.id],
                    onCancel: { appState.cancelComposingTextNote() },
                    onSave: { text in appState.addTextNote(forStep: step, text: text) }
                )
                .id("\(step.id)-composer")
            } else if takes.isEmpty {
                promptsAndCueSection
                writeTextNoteButton
            }

            if !takes.isEmpty {
                Button {
                    withAnimation(.snappy(duration: 0.2)) {
                        appState.togglePromptSection(forStepId: step.id)
                    }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: promptsVisible ? "chevron.down" : "chevron.right")
                            .font(.caption2.weight(.semibold))
                        Text("Prompts & Cue")
                            .font(.caption.weight(.semibold))
                        Text("· \(step.explorationQuestions.count) questions")
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                        Spacer()
                    }
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 4)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                if promptsVisible {
                    promptsAndCueSection
                }
            }
        }
    }

    private var notesSectionHeader: some View {
        HStack {
            Label("YOUR NOTES", systemImage: "text.alignleft")
                .font(.caption2.weight(.bold))
                .foregroundStyle(accent)

            Text("\(takes.count)")
                .font(.caption2.monospacedDigit().weight(.bold))
                .foregroundStyle(accent)
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(accent.opacity(0.14), in: Capsule())

            Spacer()

            if appState.composingTextStepId != step.id {
                Button {
                    appState.startComposingTextNote(forStep: step)
                } label: {
                    Label("Add Note", systemImage: "square.and.pencil")
                        .font(.caption.weight(.semibold))
                }
                .buttonStyle(.bordered)
                .tint(accent)
                .controlSize(.small)
            }
        }
    }

    private var writeTextNoteButton: some View {
        Button {
            appState.startComposingTextNote(forStep: step)
        } label: {
            Label("Write Text Note", systemImage: "square.and.pencil")
                .font(.subheadline.weight(.medium))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 4)
        }
        .buttonStyle(.bordered)
        .tint(accent)
    }

    private var promptsAndCueSection: some View {
        VStack(alignment: .leading, spacing: 8) {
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
        }
    }
}

private struct IOSTextNoteComposer: View {
    let accent: Color
    let selectedQuestion: String?
    let onCancel: () -> Void
    let onSave: (String) -> Void

    @State private var draft = ""
    @FocusState private var isFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("New Text Note", systemImage: "square.and.pencil")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(accent)
                Spacer()
            }

            if let selectedQuestion {
                Text("Re: \(selectedQuestion)")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }

            ZStack(alignment: .topLeading) {
                if draft.isEmpty {
                    Text("Write your thoughts for this step...")
                        .font(.body)
                        .foregroundStyle(.tertiary)
                        .padding(.top, 12)
                        .padding(.leading, 12)
                        .allowsHitTesting(false)
                }
                TextEditor(text: $draft)
                    .focused($isFocused)
                    .scrollContentBackground(.hidden)
                    .font(.body)
                    .frame(minHeight: 110)
                    .padding(6)
            }
            .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: 10))
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .strokeBorder(accent.opacity(0.65), lineWidth: 1.5)
            )

            HStack(spacing: 12) {
                Spacer()
                Button("Cancel", action: onCancel)
                    .buttonStyle(.bordered)

                Button("Save Note") {
                    onSave(draft)
                }
                .buttonStyle(.borderedProminent)
                .tint(accent)
                .disabled(draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(12)
        .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: 12))
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(accent.opacity(0.35), lineWidth: 1)
        )
        .onAppear {
            Task { @MainActor in
                await Task.yield()
                isFocused = true
            }
        }
    }
}

private struct IOSTakeCard: View {
    let take: VoiceTake
    let accent: Color
    let isPlaying: Bool
    @Binding var activeEditingTakeId: String?
    let onSaveEdit: (String) -> Void
    let onTogglePlay: () -> Void
    let onDelete: () -> Void

    @State private var isEditing = false
    @State private var draft = ""
    @FocusState private var isEditorFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 6) {
                    if take.audioPath == nil && take.durationSeconds == 0 {
                        Label("Text note", systemImage: "doc.text")
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(.secondary)
                    } else if take.durationSeconds > 0 {
                        Label(String(format: "%.1fs", take.durationSeconds), systemImage: "waveform")
                            .font(.caption2.monospacedDigit().weight(.medium))
                            .foregroundStyle(.secondary)
                    }

                    Text("·")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)

                    Text(take.createdAt, style: .time)
                        .font(.caption2)
                        .foregroundStyle(.secondary)

                    if take.isEdited {
                        Text("Edited")
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                    }

                    Spacer()

                    if take.audioPath != nil {
                        Button(action: onTogglePlay) {
                            Image(systemName: isPlaying ? "stop.fill" : "play.fill")
                                .font(.subheadline)
                                .frame(minWidth: 36, minHeight: 36)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(isPlaying ? "Stop audio" : "Play audio")
                    }

                    if !isEditing {
                        Button {
                            beginEditing()
                        } label: {
                            Label("Edit", systemImage: "pencil")
                                .font(.caption.weight(.semibold))
                        }
                        .buttonStyle(.bordered)
                        .tint(accent)
                        .controlSize(.small)
                        .accessibilityLabel("Edit note")
                    }

                    Button(role: .destructive) {
                        if isEditing {
                            cancelEditing()
                        }
                        onDelete()
                    } label: {
                        Image(systemName: "trash")
                            .font(.subheadline)
                            .frame(minWidth: 34, minHeight: 34)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(.red)
                    .accessibilityLabel("Delete note")
                }

                if isEditing {
                    TextEditor(text: $draft)
                        .focused($isEditorFocused)
                        .scrollContentBackground(.hidden)
                        .font(.body)
                        .frame(minHeight: 110)
                        .padding(8)
                        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 10))
                        .overlay(
                            RoundedRectangle(cornerRadius: 10)
                                .strokeBorder(accent.opacity(0.65), lineWidth: 1.5)
                        )

                    HStack(spacing: 12) {
                        Spacer()
                        Button {
                            cancelEditing()
                        } label: {
                            Text("Cancel")
                                .font(.subheadline.weight(.medium))
                                .padding(.horizontal, 12)
                                .frame(minWidth: 72, minHeight: 44)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.bordered)

                        Button {
                            onSaveEdit(draft)
                            cancelEditing()
                        } label: {
                            Text("Save")
                                .font(.subheadline.weight(.semibold))
                                .padding(.horizontal, 16)
                                .frame(minWidth: 72, minHeight: 44)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(accent)
                    }
                } else {
                    Text(take.editedTranscript)
                        .font(.body)
                        .lineSpacing(4)
                        .foregroundStyle(.primary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .textSelection(.enabled)

                    if let q = take.promptQuestion {
                        Text("Prompt: \(q)")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                    }
                }
        }
        .padding(.vertical, 13)
        .padding(.trailing, 13)
        .padding(.leading, isEditing ? 13 : 19)
        .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: 12))
        .overlay(alignment: .leading) {
            if !isEditing {
                RoundedRectangle(cornerRadius: 2)
                    .fill(accent)
                    .frame(width: 3.5)
                    .padding(.vertical, 10)
                    .padding(.leading, 8)
            }
        }
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(isEditing ? accent.opacity(0.55) : accent.opacity(0.22), lineWidth: 1)
        )
        .onChange(of: activeEditingTakeId) { _, newId in
            if isEditing && newId != take.id {
                isEditorFocused = false
                isEditing = false
            }
        }
    }

    private func beginEditing() {
        draft = take.editedTranscript
        activeEditingTakeId = take.id
        isEditing = true
        Task { @MainActor in
            await Task.yield()
            isEditorFocused = true
        }
    }

    private func cancelEditing() {
        isEditorFocused = false
        isEditing = false
        if activeEditingTakeId == take.id {
            activeEditingTakeId = nil
        }
    }
}
