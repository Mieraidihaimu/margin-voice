import MarginVoiceCore
import SwiftUI

struct SessionTimelineView: View {
    @ObservedObject var appState: AppState
    @State private var isEditingTitle = false
    @State private var titleDraft = ""

    var body: some View {
        if let detail = appState.activeDetail {
            HSplitView {
                stepRail(detail: detail)
                    .frame(minWidth: 240, idealWidth: 270, maxWidth: 320)

                mainTimelineStage(detail: detail)
                    .frame(minWidth: 500)
            }
            .sheet(isPresented: $appState.isCompletionCheckInPresented) {
                CompletionCheckInSheet(detail: detail) { postIntensity in
                    appState.completeActiveSession(intensityPost: postIntensity)
                }
            }
        } else {
            ContentUnavailableView(
                "No Session Selected",
                systemImage: "point.3.connected.trianglepath.dotted",
                description: Text("Pick a framework from the sidebar to begin speaking step by step.")
            )
        }
    }

    // MARK: - Left Interactive Step Rail

    private func stepRail(detail: SessionDetail) -> some View {
        let accent = categoryAccent(detail.framework.category)
        return VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 4) {
                Text("FRAMEWORK ARC")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(.secondary)
                Text(detail.framework.name)
                    .font(.headline)
                Text("\(detail.completedStepIds.count) of \(detail.framework.steps.count) steps articulated")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(14)

            Divider()

            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(detail.framework.steps.enumerated()), id: \.element.id) { index, step in
                        let isActive = index == detail.session.currentStepIndex
                        let hasTakes = !detail.takes(forStepId: step.id).isEmpty
                        let isPast = index < detail.session.currentStepIndex || hasTakes
                        let isLast = index == detail.framework.steps.count - 1

                        Button {
                            appState.selectStep(index: index)
                        } label: {
                            HStack(alignment: .top, spacing: 12) {
                                VStack(spacing: 0) {
                                    railNode(
                                        stepNumber: step.stepNumber,
                                        isActive: isActive,
                                        isCompleted: isPast && !isActive,
                                        accent: accent
                                    )
                                    if !isLast {
                                        Rectangle()
                                            .fill(isPast ? accent.opacity(0.45) : Color.secondary.opacity(0.22))
                                            .frame(width: 2, height: 34)
                                    }
                                }

                                VStack(alignment: .leading, spacing: 2) {
                                    HStack(spacing: 6) {
                                        Text(step.title)
                                            .font(.subheadline.weight(isActive ? .semibold : .medium))
                                            .foregroundStyle(isActive ? .primary : .secondary)
                                        Text(step.roleBadge)
                                            .font(.caption2.weight(.semibold))
                                            .padding(.horizontal, 5)
                                            .padding(.vertical, 1)
                                            .background(
                                                (isActive ? accent : Color.secondary).opacity(0.14),
                                                in: Capsule()
                                            )
                                    }

                                    let takes = detail.takes(forStepId: step.id)
                                    if let first = takes.first {
                                        Text(first.editedTranscript)
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                            .lineLimit(1)
                                    } else {
                                        Text(isActive ? "Active step" : "Upcoming")
                                            .font(.caption2)
                                            .foregroundStyle(.tertiary)
                                    }
                                }
                                .padding(.top, 2)

                                Spacer()
                            }
                            .padding(.horizontal, 14)
                            .padding(.vertical, 4)
                            .background(
                                RoundedRectangle(cornerRadius: 8)
                                    .fill(isActive ? accent.opacity(0.08) : Color.clear)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.vertical, 12)
            }
        }
        .background(Color(nsColor: .windowBackgroundColor))
    }

    @ViewBuilder
    private func railNode(stepNumber: Int, isActive: Bool, isCompleted: Bool, accent: Color) -> some View {
        if isActive {
            ZStack {
                Circle()
                    .fill(accent.opacity(appState.isRecording ? 0.25 : 0.16))
                    .frame(width: 26, height: 26)
                    .scaleEffect(appState.isRecording ? 1.0 + CGFloat(appState.currentAudioLevel) * 0.35 : 1.0)
                    .animation(.easeOut(duration: 0.1), value: appState.currentAudioLevel)
                Circle()
                    .strokeBorder(accent, lineWidth: 2)
                    .frame(width: 22, height: 22)
                Text("\(stepNumber)")
                    .font(.caption2.bold())
                    .foregroundStyle(accent)
            }
        } else if isCompleted {
            ZStack {
                Circle()
                    .fill(accent)
                    .frame(width: 22, height: 22)
                Image(systemName: "checkmark")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(.white)
            }
        } else {
            ZStack {
                Circle()
                    .strokeBorder(Color.secondary.opacity(0.4), lineWidth: 1.5)
                    .frame(width: 22, height: 22)
                Text("\(stepNumber)")
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
        }
    }

    // MARK: - Main Vertical Timeline Stage

    private func mainTimelineStage(detail: SessionDetail) -> some View {
        let accent = categoryAccent(detail.framework.category)
        return VStack(spacing: 0) {
            sessionHeader(detail: detail, accent: accent)
            Divider()

            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(Array(detail.framework.steps.enumerated()), id: \.element.id) { index, step in
                            let isActive = index == detail.session.currentStepIndex
                            let takes = detail.takes(forStepId: step.id)
                            let isCompleted = !takes.isEmpty || index < detail.session.currentStepIndex
                            let isLast = index == detail.framework.steps.count - 1

                            TimelineStepNodeRow(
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
                    .padding(28)
                    .frame(maxWidth: 780, alignment: .leading)
                    .frame(maxWidth: .infinity)
                }
                .onChange(of: detail.session.currentStepIndex) { _, newIdx in
                    if detail.framework.steps.indices.contains(newIdx) {
                        withAnimation(.easeInOut(duration: 0.25)) {
                            proxy.scrollTo(detail.framework.steps[newIdx].id, anchor: .center)
                        }
                    }
                }
            }
        }
        .background(Color(nsColor: .textBackgroundColor))
    }

    private func sessionHeader(detail: SessionDetail, accent: Color) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                if isEditingTitle {
                    HStack {
                        TextField("Session Title", text: $titleDraft)
                            .textFieldStyle(.roundedBorder)
                            .frame(maxWidth: 340)
                        Button("Save") {
                            appState.updateSessionTitle(titleDraft)
                            isEditingTitle = false
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.small)
                    }
                } else {
                    HStack(spacing: 8) {
                        Text(detail.session.title)
                            .font(.headline)
                            .lineLimit(1)
                        Button {
                            titleDraft = detail.session.title
                            isEditingTitle = true
                        } label: {
                            Image(systemName: "pencil")
                                .font(.caption)
                        }
                        .buttonStyle(.borderless)
                    }
                }

                HStack(spacing: 8) {
                    Text(detail.framework.category.displayName)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(accent)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(accent.opacity(0.14), in: Capsule())

                    let style = detail.framework.category.checkInStyle
                    if let pre = detail.session.intensityPre, let post = detail.session.intensityPost {
                        let delta = post - pre
                        let improved = style.isPositiveShift(pre: pre, post: post)
                        Text("\(style.metricName): \(pre) → \(post) (\(delta <= 0 ? "\(delta)" : "+\(delta)"))")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(improved ? Color.teal : Color.secondary)
                    } else {
                        Menu {
                            ForEach(1...10, id: \.self) { level in
                                Button("Start \(style.metricName): \(level)/10") {
                                    appState.updatePreIntensity(level)
                                }
                            }
                        } label: {
                            Text(detail.session.intensityPre.map { "Start: \($0)/10" } ?? "+ Start \(style.metricName)")
                                .font(.caption)
                        }
                        .menuStyle(.borderlessButton)
                        .fixedSize()
                    }

                    if detail.session.isCompleted {
                        Label("Completed", systemImage: "checkmark.seal.fill")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.teal)
                    }
                }
            }

            Spacer()

            if detail.session.isCompleted {
                Button("Reopen") {
                    appState.reopenActiveSession()
                }
                .controlSize(.small)
            } else {
                Button("Finish & Check-In") {
                    appState.isCompletionCheckInPresented = true
                }
                .controlSize(.small)
                .buttonStyle(.bordered)
            }

            Button {
                appState.exportActiveSessionMarkdown()
            } label: {
                Label("Export .md", systemImage: "square.and.arrow.up")
            }
            .controlSize(.small)
            .buttonStyle(.borderedProminent)
            .tint(accent)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .background(.bar)
    }
}

private struct TimelineStepNodeRow: View {
    let step: FrameworkStepTemplate
    let isActive: Bool
    let isCompleted: Bool
    let isLast: Bool
    let isExpanded: Bool
    let takes: [VoiceTake]
    let accent: Color
    @ObservedObject var appState: AppState
    let onActivate: () -> Void
    let onToggleExpand: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            // Timeline node & spine connector
            VStack(spacing: 0) {
                stepBadgeNode
                if !isLast {
                    Rectangle()
                        .fill(isCompleted ? accent.opacity(0.4) : Color.secondary.opacity(0.2))
                        .frame(width: 2)
                        .frame(maxHeight: .infinity)
                        .padding(.vertical, 4)
                }
            }
            .frame(width: 34)

            // Step content card
            VStack(alignment: .leading, spacing: 12) {
                stepHeaderRow

                if isExpanded {
                    expandedStepBody
                } else if !takes.isEmpty {
                    collapsedPreview
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 14)
                    .fill(isActive ? accent.opacity(0.06) : Color(nsColor: .controlBackgroundColor))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14)
                    .strokeBorder(
                        isActive ? accent.opacity(0.48) : Color.secondary.opacity(0.15),
                        lineWidth: isActive ? 1.4 : 1
                    )
            )
            .padding(.bottom, isLast ? 0 : 18)
        }
    }

    @ViewBuilder
    private var stepBadgeNode: some View {
        if isActive {
            ZStack {
                Circle()
                    .fill(accent.opacity(appState.isRecording ? 0.28 : 0.16))
                    .frame(width: 34, height: 34)
                    .scaleEffect(appState.isRecording ? 1.0 + CGFloat(appState.currentAudioLevel) * 0.45 : 1.0)
                    .animation(.easeOut(duration: 0.1), value: appState.currentAudioLevel)
                Circle()
                    .strokeBorder(accent, lineWidth: 2.2)
                    .frame(width: 28, height: 28)
                Text("\(step.stepNumber)")
                    .font(.caption.bold())
                    .foregroundStyle(accent)
            }
        } else if isCompleted {
            ZStack {
                Circle()
                    .fill(accent)
                    .frame(width: 28, height: 28)
                Image(systemName: "checkmark")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(.white)
            }
        } else {
            ZStack {
                Circle()
                    .strokeBorder(Color.secondary.opacity(0.45), lineWidth: 1.5)
                    .frame(width: 28, height: 28)
                Text("\(step.stepNumber)")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var stepHeaderRow: some View {
        HStack(spacing: 8) {
            Text(step.title)
                .font(.title3.weight(.semibold))
                .foregroundStyle(isActive || isCompleted ? .primary : .secondary)

            Text(step.roleBadge)
                .font(.caption.weight(.semibold))
                .foregroundStyle(isActive ? accent : .secondary)
                .padding(.horizontal, 8)
                .padding(.vertical, 2)
                .background((isActive ? accent : Color.secondary).opacity(0.14), in: Capsule())

            Spacer()

            if !takes.isEmpty {
                let totalSec = Int(takes.reduce(0) { $0 + $1.durationSeconds }.rounded())
                Text(totalSec > 0 ? "\(takes.count) note\(takes.count == 1 ? "" : "s") · \(totalSec)s" : "\(takes.count) note\(takes.count == 1 ? "" : "s")")
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(.secondary)
            }

            if !isActive {
                Button(isExpanded ? "Collapse" : "Focus") {
                    if isExpanded {
                        onToggleExpand()
                    } else {
                        onActivate()
                    }
                }
                .controlSize(.small)
                .buttonStyle(.bordered)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture {
            if !isActive {
                onToggleExpand()
            }
        }
    }

    private var collapsedPreview: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(takes.map(\.editedTranscript).joined(separator: " "))
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .lineLimit(2)
        }
        .contentShape(Rectangle())
        .onTapGesture(perform: onToggleExpand)
    }

    private var expandedStepBody: some View {
        let isComposingHere = appState.composingTextStepId == step.id
        let promptsVisible = takes.isEmpty || appState.expandedPromptStepIds.contains(step.id)

        return VStack(alignment: .leading, spacing: 14) {
            if !takes.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 6) {
                        Label("YOUR NOTES", systemImage: "text.alignleft")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(accent)

                        Text("\(takes.count)")
                            .font(.caption2.monospacedDigit().weight(.bold))
                            .foregroundStyle(accent)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 1)
                            .background(accent.opacity(0.14), in: Capsule())

                        Spacer()
                    }

                    ForEach(takes) { take in
                        TakeCardView(
                            take: take,
                            accent: accent,
                            isPlaying: appState.playingTakeId == take.id,
                            onSaveEdit: { updated in
                                appState.updateTakeTranscript(take, text: updated)
                            },
                            onTogglePlay: { appState.togglePlayback(for: take) },
                            onDelete: { appState.deleteTake(take) }
                        )
                    }
                }
            }

            if isComposingHere {
                MacTextNoteComposer(
                    accent: accent,
                    selectedQuestion: appState.selectedQuestionByStepId[step.id],
                    onCancel: { appState.cancelComposingTextNote() },
                    onSave: { text in appState.addTextNote(forStep: step, text: text) }
                )
            }

            if takes.isEmpty {
                promptsAndCueSection
            } else {
                Button {
                    withAnimation(.snappy(duration: 0.18)) {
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
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                if promptsVisible {
                    promptsAndCueSection
                }
            }

            // Step Action Bar
            HStack(spacing: 10) {
                Button {
                    if appState.isRecording {
                        appState.endPushToTalk()
                    } else {
                        appState.beginPushToTalk(forStep: step)
                    }
                } label: {
                    Label(
                        appState.isRecording ? "Stop Speaking" : (takes.isEmpty ? "Speak This Step (Option–Space)" : "Add Voice Take"),
                        systemImage: appState.isRecording ? "stop.circle.fill" : "mic.circle.fill"
                    )
                }
                .buttonStyle(.borderedProminent)
                .tint(appState.isRecording ? .red : accent)
                .disabled(appState.isTranscribing)

                if !isComposingHere {
                    Button {
                        appState.startComposingTextNote(forStep: step)
                    } label: {
                        Label("Write Note", systemImage: "square.and.pencil")
                    }
                    .buttonStyle(.bordered)
                    .disabled(appState.isRecording || appState.isTranscribing)
                }

                Spacer()

                if isActive {
                    if step.stepNumber > 1 {
                        Button("Previous") {
                            appState.previousStep()
                        }
                    }
                    Button(isLast ? "Finish & Check-In" : "Next Step →") {
                        appState.nextStep()
                    }
                    .buttonStyle(.bordered)
                }
            }
        }
    }

    private var promptsAndCueSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 6) {
                Text("EXPLORATION QUESTIONS (CLICK TO FOCUS)")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(.secondary)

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
                        .padding(.horizontal, 10)
                        .padding(.vertical, 8)
                        .background(
                            RoundedRectangle(cornerRadius: 8)
                                .fill(isSelected ? accent.opacity(0.12) : Color.secondary.opacity(0.06))
                        )
                    }
                    .buttonStyle(.plain)
                }
            }

            HStack(spacing: 8) {
                Image(systemName: "quote.bubble.fill")
                    .foregroundStyle(accent)
                Text(step.articulationCue)
                    .font(.callout.italic())
                    .foregroundStyle(.secondary)
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(accent.opacity(0.08), in: RoundedRectangle(cornerRadius: 8))
        }
    }
}

private struct MacTextNoteComposer: View {
    let accent: Color
    let selectedQuestion: String?
    let onCancel: () -> Void
    let onSave: (String) -> Void

    @State private var draft = ""
    @FocusState private var isFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label("New Text Note", systemImage: "square.and.pencil")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(accent)
                Spacer()
                if let selectedQuestion {
                    Text("Re: \(selectedQuestion)")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }

            ZStack(alignment: .topLeading) {
                if draft.isEmpty {
                    Text("Write your thoughts for this step...")
                        .font(.body)
                        .foregroundStyle(.tertiary)
                        .padding(.top, 8)
                        .padding(.leading, 8)
                        .allowsHitTesting(false)
                }
                TextEditor(text: $draft)
                    .focused($isFocused)
                    .font(.body)
                    .frame(minHeight: 88)
                    .padding(4)
                    .scrollContentBackground(.hidden)
            }
            .background(Color(nsColor: .textBackgroundColor), in: RoundedRectangle(cornerRadius: 8))
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .strokeBorder(accent.opacity(0.6), lineWidth: 1.3)
            )

            HStack {
                Spacer()
                Button("Cancel", action: onCancel)
                    .controlSize(.small)
                Button("Save Note") {
                    onSave(draft)
                }
                .buttonStyle(.borderedProminent)
                .tint(accent)
                .controlSize(.small)
                .keyboardShortcut(.return, modifiers: .command)
                .disabled(draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(12)
        .background(Color(nsColor: .textBackgroundColor), in: RoundedRectangle(cornerRadius: 10))
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .strokeBorder(accent.opacity(0.32), lineWidth: 1)
        )
        .onAppear {
            isFocused = true
        }
    }
}

private struct TakeCardView: View {
    let take: VoiceTake
    let accent: Color
    let isPlaying: Bool
    let onSaveEdit: (String) -> Void
    let onTogglePlay: () -> Void
    let onDelete: () -> Void

    @State private var isEditing = false
    @State private var draft = ""
    @FocusState private var isEditorFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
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
                            Label(isPlaying ? "Stop" : "Play", systemImage: isPlaying ? "stop.fill" : "play.fill")
                                .font(.caption)
                        }
                        .buttonStyle(.borderless)
                    }

                    if !isEditing {
                        Button {
                            draft = take.editedTranscript
                            isEditing = true
                            isEditorFocused = true
                        } label: {
                            Label("Edit", systemImage: "pencil")
                                .font(.caption.weight(.semibold))
                        }
                        .buttonStyle(.bordered)
                        .tint(accent)
                        .controlSize(.small)
                    }

                    Button(role: .destructive) {
                        isEditing = false
                        onDelete()
                    } label: {
                        Image(systemName: "trash")
                            .font(.caption)
                    }
                    .buttonStyle(.borderless)
                    .help("Delete note")
                }

                if isEditing {
                    TextEditor(text: $draft)
                        .focused($isEditorFocused)
                        .font(.body)
                        .frame(minHeight: 80)
                        .padding(6)
                        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 8))
                        .overlay(
                            RoundedRectangle(cornerRadius: 8)
                                .strokeBorder(accent.opacity(0.6), lineWidth: 1.3)
                        )

                    HStack {
                        Spacer()
                        Button("Cancel") {
                            isEditorFocused = false
                            isEditing = false
                        }
                        .controlSize(.small)

                        Button("Save") {
                            onSaveEdit(draft)
                            isEditorFocused = false
                            isEditing = false
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(accent)
                        .controlSize(.small)
                        .keyboardShortcut(.return, modifiers: .command)
                    }
                } else {
                    Text(take.editedTranscript)
                        .font(.system(size: 15))
                        .lineSpacing(4)
                        .foregroundStyle(.primary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .textSelection(.enabled)

                    if let q = take.promptQuestion {
                        Text("Prompt: \(q)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                    }
                }
        }
        .padding(.vertical, 14)
        .padding(.trailing, 14)
        .padding(.leading, isEditing ? 14 : 21)
        .background(Color(nsColor: .textBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
        .overlay(alignment: .leading) {
            if !isEditing {
                RoundedRectangle(cornerRadius: 2)
                    .fill(accent)
                    .frame(width: 3.5)
                    .padding(.vertical, 10)
                    .padding(.leading, 9)
            }
        }
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(isEditing ? accent.opacity(0.55) : accent.opacity(0.22), lineWidth: 1)
        )
    }
}

private struct CompletionCheckInSheet: View {
    @Environment(\.dismiss) private var dismiss
    let detail: SessionDetail
    let onComplete: (Int?) -> Void

    @State private var postIntensity: Double = 4

    var body: some View {
        let style = detail.framework.category.checkInStyle
        return VStack(alignment: .leading, spacing: 18) {
            Text("Session Check-In & Closure")
                .font(.title3.weight(.semibold))

            if let pre = detail.session.intensityPre {
                Text(style == .clarity
                     ? "You started at clarity \(pre)/10. How crisp and actionable does the idea feel right now?"
                     : "You started at intensity \(pre)/10. How strong is the feeling or tension right now?")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else {
                Text(style == .clarity
                     ? "How crisp and actionable does your idea feel after stepping through \(detail.framework.name)?"
                     : "How calm or intense do you feel after articulating through \(detail.framework.name)?")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            VStack(spacing: 6) {
                HStack {
                    Text("Current \(style.metricName)")
                        .font(.subheadline.weight(.medium))
                    Spacer()
                    Text("\(Int(postIntensity))/10")
                        .font(.title3.monospacedDigit().bold())
                        .foregroundStyle(.teal)
                }
                Slider(value: $postIntensity, in: 1...10, step: 1)
                HStack {
                    Text("1 \(style.lowAnchor)")
                    Spacer()
                    Text("5 \(style.midAnchor)")
                    Spacer()
                    Text("10 \(style.highAnchor)")
                }
                .font(.caption2)
                .foregroundStyle(.secondary)
            }
            .padding(12)
            .background(Color.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))

            HStack {
                Button("Skip Rating & Complete") {
                    onComplete(nil)
                    dismiss()
                }
                .buttonStyle(.borderless)

                Spacer()

                Button("Cancel") {
                    dismiss()
                }
                Button("Complete Session") {
                    onComplete(Int(postIntensity))
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .padding(22)
        .frame(width: 440)
        .onAppear {
            postIntensity = Double(style.defaultPostRating(fromPre: detail.session.intensityPre))
        }
    }
}
