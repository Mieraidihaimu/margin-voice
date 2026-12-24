import MarginVoiceUI
import Charts
import MarginVoiceCore
import SwiftUI
import UIKit

struct IOSWritingPracticeView: View {
    @ObservedObject var practiceState: WritingPracticeState

    @State private var isProgressPresented: Bool = false
    @State private var inspectedAttempt: WritingAttempt?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if let status = practiceState.statusMessage {
                    statusPill(status)
                }

                drillsContent
            }
            .padding(.horizontal, 18)
            .padding(.top, 10)
            .padding(.bottom, 32)
            .frame(maxWidth: 820)
            .frame(maxWidth: .infinity)
        }
        .background(MVTheme.paperBackground.ignoresSafeArea())
        .searchable(
            text: $practiceState.searchText,
            placement: .navigationBarDrawer(displayMode: .automatic),
            prompt: "Search drills"
        )
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    isProgressPresented = true
                } label: {
                    Image(systemName: "chart.bar")
                        .frame(minWidth: 36, minHeight: 36)
                }
                .accessibilityLabel("Articulation progress")
            }
        }
        .sheet(isPresented: $isProgressPresented) {
            IOSWritingProgressSheet(
                practiceState: practiceState,
                onSelectAttempt: { attempt in
                    isProgressPresented = false
                    inspectedAttempt = attempt
                }
            )
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
        }
        .sheet(item: $inspectedAttempt) { attempt in
            IOSWritingAttemptSheet(attempt: attempt, practiceState: practiceState)
        }
        .alert(
            "Articulate",
            isPresented: Binding(
                get: { practiceState.activeBite == nil && practiceState.errorMessage != nil },
                set: { if !$0 { practiceState.errorMessage = nil } }
            )
        ) {
            Button("OK", role: .cancel) {
                practiceState.errorMessage = nil
            }
        } message: {
            Text(practiceState.errorMessage ?? "")
        }
    }

    // MARK: - Drills Content

    private var isDefaultUnfiltered: Bool {
        practiceState.searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && practiceState.selectedPillarFilter == nil
    }

    @ViewBuilder
    private var drillsContent: some View {
        let upNext = isDefaultUnfiltered ? practiceState.overview.upNext : nil
        if let upNext {
            upNextHeroCard(upNext)
        }

        pillarFilterBar

        let bites = practiceState.filteredBites.filter { bite in
            guard let upNext else { return true }
            return bite.id != upNext.bite.id
        }

        if bites.isEmpty {
            ContentUnavailableView(
                "No Matching Drills",
                systemImage: "magnifyingglass",
                description: Text("Try clearing your search or choosing All skills.")
            )
            .padding(.vertical, 28)
        } else {
            ForEach(WritingPillar.allCases) { pillar in
                let pillarBites = bites.filter { $0.pillar == pillar }
                if !pillarBites.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        Text(pillar.displayName)
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(Studio.secondary)

                        ForEach(pillarBites) { bite in
                            biteRowCard(bite)
                        }
                    }
                }
            }
        }
    }

    private func upNextHeroCard(_ item: WritingUpNextItem) -> some View {
        FeaturedDrill(item) {
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            practiceState.startBite(item.bite, drill: item.recommendedDrill)
        }
    }

    private var pillarFilterBar: some View {
        HStack {
            Text("Drills")
                .font(.headline)
                .foregroundStyle(Studio.ink)
            Spacer()
            Menu {
                Picker("Skill", selection: $practiceState.selectedPillarFilter) {
                    Text("All skills").tag(nil as WritingPillar?)
                    ForEach(WritingPillar.allCases) { pillar in
                        Text(pillar.displayName).tag(Optional(pillar))
                    }
                }
                .pickerStyle(.inline)
            } label: {
                HStack(spacing: 6) {
                    Text(practiceState.selectedPillarFilter?.displayName ?? "All skills")
                        .multilineTextAlignment(.trailing)
                    Image(systemName: "chevron.down")
                        .font(.caption.bold())
                }
                .font(.subheadline.weight(.medium))
                .frame(minHeight: 44)
            }
        }
    }

    private func biteRowCard(_ bite: WritingBite) -> some View {
        let mastery = practiceState.overview.masteryByBiteId[bite.id]
        let isDue = mastery?.isDue() ?? false

        return Button {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            practiceState.startBite(bite)
        } label: {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: bite.iconName)
                    .font(.subheadline)
                    .foregroundStyle(Studio.accent)
                    .frame(width: 38, height: 38)
                    .background(Studio.muted, in: Circle())

                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(bite.title)
                            .font(.headline.weight(.medium))
                            .fontDesign(.serif)
                            .foregroundStyle(.primary)
                        Spacer()
                        if isDue {
                            Text("Due")
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(MVTheme.warmAmber)
                        } else if let mastery, mastery.attemptsCount > 0 {
                            Text("\(mastery.attemptsCount)×")
                                .font(.caption2.monospacedDigit())
                                .foregroundStyle(.tertiary)
                        }
                    }

                    Text(bite.mentalModel)
                        .font(.subheadline)
                        .foregroundStyle(Studio.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .multilineTextAlignment(.leading)
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .mvEditorialCard(cornerRadius: 14)
        }
        .buttonStyle(.plain)
    }

    private func statusPill(_ message: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(MVTheme.accent)
            Text(message)
                .font(.caption.weight(.medium))
            Spacer()
            Button {
                practiceState.statusMessage = nil
            } label: {
                Image(systemName: "xmark")
                    .font(.caption2)
            }
            .buttonStyle(.plain)
        }
        .padding(12)
        .mvEditorialCard(cornerRadius: 12)
    }
}

private struct IOSWritingProgressSheet: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var practiceState: WritingPracticeState
    let onSelectAttempt: (WritingAttempt) -> Void

    var body: some View {
        let ov = practiceState.overview
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    HStack(spacing: 12) {
                        summaryStat(label: "Practiced", value: "\(ov.sharpCount) of \(ov.totalBites)")
                        summaryStat(label: "Due", value: "\(ov.dueCount)")
                        summaryStat(
                            label: "Average",
                            value: ov.totalAttempts > 0 ? "\(Int((ov.averageRubricScore * 100).rounded()))%" : "—"
                        )
                    }

                    if ov.recentAttempts.isEmpty {
                        ContentUnavailableView(
                            "No Drills Completed Yet",
                            systemImage: "text.alignleft",
                            description: Text("Complete your first articulation drill to track structure and consistency.")
                        )
                        .padding(.top, 24)
                    } else {
                        if ov.trendPoints.count >= 2 {
                            VStack(alignment: .leading, spacing: 8) {
                                Text("Clarity Trend")
                                    .font(.headline.weight(.medium))
                                    .fontDesign(.serif)
                                Chart(ov.trendPoints) { point in
                                    AreaMark(
                                        x: .value("Drill", point.index),
                                        y: .value("Score", point.rubricScore * 100)
                                    )
                                    .foregroundStyle(MVTheme.accent.opacity(0.18))
                                    LineMark(
                                        x: .value("Drill", point.index),
                                        y: .value("Score", point.rubricScore * 100)
                                    )
                                    .foregroundStyle(MVTheme.accent)
                                    .interpolationMethod(.catmullRom)
                                }
                                .chartYScale(domain: 0...100)
                                .chartXAxis(.hidden)
                                .frame(height: 120)
                            }
                            .padding(16)
                            .mvEditorialCard(cornerRadius: 14)
                        }

                        VStack(alignment: .leading, spacing: 10) {
                            Text("Recent Drills")
                                .font(.footnote.weight(.medium))
                                .foregroundStyle(.secondary)

                            ForEach(ov.recentAttempts) { attempt in
                                let bite = WritingCatalog.bite(withId: attempt.biteId)
                                let pct = Int((attempt.rubricScore * 100).rounded())
                                Button {
                                    onSelectAttempt(attempt)
                                } label: {
                                    HStack(spacing: 10) {
                                        Image(systemName: attempt.inputMode == .voice ? "mic.fill" : "keyboard")
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                            .frame(width: 24)

                                        VStack(alignment: .leading, spacing: 3) {
                                            HStack {
                                                Text(bite?.title ?? attempt.biteId)
                                                    .font(.subheadline.weight(.medium))
                                                    .fontDesign(.serif)
                                                    .foregroundStyle(.primary)
                                                Spacer()
                                                Text("\(pct)% · \(attempt.confidence.title)")
                                                    .font(.caption2.monospacedDigit())
                                                    .foregroundStyle(.secondary)
                                            }
                                            Text(attempt.transcript)
                                                .font(.caption)
                                                .foregroundStyle(.secondary)
                                                .lineLimit(2)
                                                .multilineTextAlignment(.leading)
                                        }
                                    }
                                    .padding(14)
                                    .mvEditorialCard(cornerRadius: 12)
                                }
                                .buttonStyle(.plain)
                                .contextMenu {
                                    Button("Inspect") { onSelectAttempt(attempt) }
                                    Button("Delete", role: .destructive) {
                                        practiceState.deleteAttempt(attempt)
                                    }
                                }
                            }
                        }
                    }
                }
                .padding(20)
            }
            .background(MVTheme.paperBackground.ignoresSafeArea())
            .navigationTitle("Articulation Progress")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    private func summaryStat(label: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.headline.monospacedDigit())
                .foregroundStyle(.primary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .mvEditorialCard(cornerRadius: 12)
    }
}

// MARK: - Focused Full-Screen Bite Flow

struct IOSWritingBiteFlowView: View {
    @ObservedObject var practiceState: WritingPracticeState
    @ObservedObject var voiceModels: IOSVoiceModels

    @State private var textDrillStartedAt: Date?

    var body: some View {
        NavigationStack {
            if let active = practiceState.activeBite {
                let accent = iosPillarAccent(active.bite.pillar)
                VStack(spacing: 0) {
                    stepProgressHeader(active, accent: accent)
                    Divider()

                    ScrollView {
                        VStack(alignment: .leading, spacing: 18) {
                            switch active.stage {
                            case .learn:
                                learnStageView(active, accent: accent)
                            case .drill:
                                drillStageView(active, accent: accent)
                            case .audit:
                                auditStageView(active, accent: accent)
                            }
                        }
                        .padding(16)
                    }
                }
                .navigationTitle(active.bite.title)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Button("Close") {
                            practiceState.closeActiveBite()
                        }
                        .disabled(practiceState.isRecording || practiceState.isTranscribing)
                    }

                    ToolbarItem(placement: .topBarTrailing) {
                        if active.stage == .drill {
                            Button(active.inputMode == .voice ? "Draft in text" : "Speak instead") {
                                practiceState.toggleInputMode()
                            }
                            .disabled(practiceState.isRecording || practiceState.isTranscribing)
                        }
                    }
                }
            }
        }
        .alert(
            "Articulate",
            isPresented: Binding(
                get: { practiceState.activeBite != nil && practiceState.errorMessage != nil },
                set: { if !$0 { practiceState.errorMessage = nil } }
            )
        ) {
            Button("OK", role: .cancel) { practiceState.errorMessage = nil }
        } message: {
            Text(practiceState.errorMessage ?? "")
        }
    }

    private func stepProgressHeader(_ active: WritingActiveBite, accent: Color) -> some View {
        HStack(spacing: 8) {
            ForEach(WritingBiteStage.allCases, id: \.rawValue) { stage in
                let isCurrent = active.stage == stage
                let isDone = active.stage.rawValue > stage.rawValue
                HStack(spacing: 5) {
                    Text("\(stage.rawValue + 1)")
                        .font(.caption2.bold().monospacedDigit())
                        .frame(width: 20, height: 20)
                        .background(
                            isCurrent ? accent : (isDone ? Color.teal : Color.secondary.opacity(0.2)),
                            in: Circle()
                        )
                        .foregroundStyle(isCurrent || isDone ? .white : .secondary)
                    Text(stage.title)
                        .font(.caption.weight(isCurrent ? .semibold : .regular))
                        .foregroundStyle(isCurrent ? .primary : .secondary)
                }
                if stage != .audit {
                    Spacer()
                }
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 10)
        .background(Color(.systemGroupedBackground))
    }

    // MARK: Stage 1 - Model

    private func learnStageView(_ active: WritingActiveBite, accent: Color) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 6) {
                Text(active.bite.pillar.displayName.uppercased())
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(accent)
                Text(active.bite.mentalModel)
                    .font(.headline)
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(accent.opacity(0.1), in: RoundedRectangle(cornerRadius: 12))
            }

            VStack(alignment: .leading, spacing: 6) {
                Label(active.bite.whenToUse, systemImage: "checkmark.seal")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Label("Avoid: \(active.bite.antiPattern)", systemImage: "exclamationmark.triangle")
                    .font(.caption)
                    .foregroundStyle(.orange)
            }

            // Before / After contrast
            VStack(alignment: .leading, spacing: 10) {
                Text("Before")
                    .font(.caption2.bold())
                    .foregroundStyle(.orange)
                Text(active.bite.beforeExample)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.orange.opacity(0.08), in: RoundedRectangle(cornerRadius: 8))

                Text("After (Role-Tagged)")
                    .font(.caption2.bold())
                    .foregroundStyle(accent)
                ForEach(active.bite.afterSegments) { segment in
                    HStack(alignment: .top, spacing: 8) {
                        Text(segment.role)
                            .font(.caption2.bold())
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(accent.opacity(0.16), in: RoundedRectangle(cornerRadius: 4))
                            .foregroundStyle(accent)
                        Text(segment.text)
                            .font(.caption)
                    }
                }
            }
            .padding(14)
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14))

            // Scenario card
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Label("Your Drill: \(active.drill.title)", systemImage: "target")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(accent)
                    Spacer()
                    Button("Swap") {
                        practiceState.cycleNextDrill()
                    }
                    .font(.caption.weight(.medium))
                }
                Text(active.drill.prompt)
                    .font(.subheadline)
                Text("Audience: \(active.drill.audience) · \(active.drill.targetSeconds)s cap")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            .padding(14)
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14))

            VStack(spacing: 10) {
                Button {
                    textDrillStartedAt = Date()
                    UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                    practiceState.advanceToDrill(inputMode: .text)
                } label: {
                    Label("Draft in Text", systemImage: "square.and.pencil")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                }
                .buttonStyle(.borderedProminent)
                .tint(accent)

                Button {
                    textDrillStartedAt = Date()
                    practiceState.advanceToDrill(inputMode: .voice)
                } label: {
                    Label("Speak Instead (\(active.drill.targetSeconds)s)", systemImage: "mic.fill")
                        .font(.subheadline.weight(.medium))
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
            }
        }
    }

    // MARK: Stage 2 - Drill

    private func drillStageView(_ active: WritingActiveBite, accent: Color) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 8) {
                Text("SCENARIO · \(active.drill.audience.uppercased())")
                    .font(.caption2.bold())
                    .foregroundStyle(accent)
                Text(active.drill.prompt)
                    .font(.body.weight(.medium))

                if let cue = active.drill.starterCue {
                    Toggle("Starter Cue", isOn: Binding(
                        get: { active.showStarterCue },
                        set: { practiceState.activeBite?.showStarterCue = $0 }
                    ))
                    .font(.caption)

                    if active.showStarterCue {
                        Text("“\(cue)”")
                            .font(.callout.italic())
                            .foregroundStyle(.secondary)
                            .padding(10)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: 8))
                    }
                }

                DisclosureGroup("Peek Structure", isExpanded: Binding(
                    get: { active.showExampleInDrill },
                    set: { practiceState.activeBite?.showExampleInDrill = $0 }
                )) {
                    Text(active.bite.mentalModel)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .padding(.top, 4)
                }
                .font(.caption.weight(.medium))
            }
            .padding(14)
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14))

            if active.inputMode == .voice {
                let target = max(1, active.drill.targetSeconds)
                let remaining = max(0, Double(target) - practiceState.recordingElapsed)
                let progress = min(1.0, practiceState.recordingElapsed / Double(target))

                VStack(spacing: 18) {
                    if !voiceModels.hasTranscriptionModel || voiceModels.isDownloading {
                        IOSVoiceModelSetup(voiceModels: voiceModels)
                    }
                    ZStack {
                        Circle()
                            .stroke(Color.secondary.opacity(0.2), lineWidth: 10)
                        Circle()
                            .trim(from: 0, to: progress)
                            .stroke(
                                practiceState.isRecording ? Color.red : accent,
                                style: StrokeStyle(lineWidth: 10, lineCap: .round)
                            )
                            .rotationEffect(.degrees(-90))

                        VStack(spacing: 2) {
                            Text(formatClock(remaining))
                                .font(.system(size: 30, weight: .bold, design: .rounded).monospacedDigit())
                            Text(practiceState.isRecording ? "Speaking" : (practiceState.isTranscribing ? "Transcribing" : "\(target)s cap"))
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .frame(width: 144, height: 144)

                    RecordingWaveform(levels: practiceState.waveformLevels)
                        .foregroundStyle(practiceState.isRecording ? Color.red : accent.opacity(0.4))
                        .frame(maxWidth: 194)
                        .frame(height: 44)
                        .accessibilityHidden(!practiceState.isRecording)

                    if practiceState.isTranscribing {
                        HStack(spacing: 8) {
                            ProgressView()
                            Text("Transcribing on-device...")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    } else {
                        Button {
                            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                            practiceState.toggleVoiceRecording()
                        } label: {
                            Label(
                                practiceState.isRecording ? "Stop & Transcribe" : "Tap to Speak",
                                systemImage: practiceState.isRecording ? "stop.circle.fill" : "mic.circle.fill"
                            )
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(practiceState.isRecording ? .red : accent)
                        .disabled(!practiceState.isRecording && !voiceModels.canStartRecording)
                    }
                }
                .padding(.top, 8)
            } else {
                let sentences = WritingScheduler.sentenceCount(in: active.draftText)
                let words = WritingScheduler.wordCount(in: active.draftText)
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text("Target: \(active.drill.sentenceTarget)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text("^[\(sentences) sentence](inflect: true) · ^[\(words) word](inflect: true)")
                            .font(.caption.monospacedDigit().weight(.semibold))
                            .foregroundStyle(.teal)
                    }

                    TextEditor(text: Binding(
                        get: { active.draftText },
                        set: { practiceState.activeBite?.draftText = $0 }
                    ))
                    .frame(minHeight: 160)
                    .padding(8)
                    .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12))

                    Button {
                        let elapsed = textDrillStartedAt.map { Date().timeIntervalSince($0) } ?? 30
                        practiceState.submitTextDrill(elapsedSeconds: elapsed)
                    } label: {
                        Label("Run Rubric Audit", systemImage: "checklist")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(accent)
                    .disabled(active.draftText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }

    // MARK: Stage 3 - Audit

    private func auditStageView(_ active: WritingActiveBite, accent: Color) -> some View {
        let scorePct = Int((active.currentRubricScore * 100).rounded())
        return VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("YOUR RESPONSE")
                        .font(.caption2.bold())
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text("\(scorePct)% Rubric")
                        .font(.caption.monospacedDigit().bold())
                        .foregroundStyle(scorePct >= 75 ? .teal : .orange)
                }

                TextEditor(text: Binding(
                    get: { active.transcript },
                    set: { practiceState.activeBite?.transcript = $0 }
                ))
                .frame(minHeight: 100)
                .padding(8)
                .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12))
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("Structural Self-Audit")
                    .font(.subheadline.weight(.semibold))

                ForEach(active.bite.rubricCriteria) { item in
                    let isChecked = active.rubricResults[item.id] == true
                    Button {
                        UIImpactFeedbackGenerator(style: .light).impactOccurred()
                        practiceState.toggleRubricItem(id: item.id)
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: isChecked ? "checkmark.square.fill" : "square")
                                .font(.title3)
                                .foregroundStyle(isChecked ? .teal : .secondary)
                            Text(item.question)
                                .font(.subheadline)
                                .foregroundStyle(.primary)
                                .multilineTextAlignment(.leading)
                            Spacer()
                        }
                        .padding(12)
                        .background(
                            isChecked ? Color.teal.opacity(0.1) : Color(.secondarySystemGroupedBackground),
                            in: RoundedRectangle(cornerRadius: 10)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }

            TextField(
                "Optional note: What would you tighten next time?",
                text: Binding(
                    get: { active.reflectionNote },
                    set: { practiceState.activeBite?.reflectionNote = $0 }
                )
            )
            .textFieldStyle(.roundedBorder)

            Button {
                textDrillStartedAt = Date()
                practiceState.retryDrill()
            } label: {
                Label("Retry Take", systemImage: "arrow.counterclockwise")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)

            VStack(alignment: .leading, spacing: 8) {
                Text("Spaced Readiness")
                    .font(.subheadline.weight(.semibold))
                let currentBox = practiceState.overview.masteryByBiteId[active.bite.id]?.leitnerBox ?? 0
                HStack(spacing: 8) {
                    ForEach(WritingConfidence.allCases) { confidence in
                        let next = WritingScheduler.nextReview(currentBox: currentBox, confidence: confidence)
                        Button {
                            UINotificationFeedbackGenerator().notificationOccurred(.success)
                            practiceState.completeAudit(confidence: confidence)
                        } label: {
                            VStack(spacing: 2) {
                                Text(confidence.title)
                                    .font(.subheadline.weight(.semibold))
                                Text("\(next.intervalDays)d")
                                    .font(.caption2)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(iosConfidenceColor(confidence))
                    }
                }
            }
        }
    }

    private func formatClock(_ seconds: TimeInterval) -> String {
        let total = max(0, Int(ceil(seconds)))
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}

struct IOSWritingAttemptSheet: View {
    let attempt: WritingAttempt
    @ObservedObject var practiceState: WritingPracticeState
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let bite = WritingCatalog.bite(withId: attempt.biteId)
        let drill = bite?.drills.first { $0.id == attempt.drillId }
        let results = attempt.rubricResults

        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if let drill {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("DRILL · \(drill.audience)")
                                .font(.caption2.bold())
                                .foregroundStyle(.secondary)
                            Text(drill.prompt)
                                .font(.subheadline)
                        }
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 10))
                    }

                    Text(attempt.transcript)
                        .font(.body)
                        .textSelection(.enabled)

                    if let criteria = bite?.rubricCriteria {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("RUBRIC")
                                .font(.caption2.bold())
                                .foregroundStyle(.secondary)
                            ForEach(criteria) { item in
                                let passed = results[item.id] == true
                                HStack(spacing: 8) {
                                    Image(systemName: passed ? "checkmark.circle.fill" : "circle")
                                        .foregroundStyle(passed ? .teal : .secondary)
                                    Text(item.question)
                                        .font(.caption)
                                }
                            }
                        }
                    }

                    if let note = attempt.reflectionNote, !note.isEmpty {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("MICRO-REFLECTION")
                                .font(.caption2.bold())
                                .foregroundStyle(.secondary)
                            Text(note)
                                .font(.callout)
                        }
                    }

                    if attempt.audioFilename != nil {
                        Button {
                            practiceState.togglePlayback(for: attempt)
                        } label: {
                            Label(
                                practiceState.playingAttemptId == attempt.id ? "Stop Audio" : "Play Recorded Clip",
                                systemImage: practiceState.playingAttemptId == attempt.id ? "stop.fill" : "play.fill"
                            )
                            .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                    }
                }
                .padding(16)
            }
            .navigationTitle(bite?.title ?? "Drill Attempt")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Done") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    ShareLink(item: practiceState.markdown(for: attempt)) {
                        Image(systemName: "square.and.arrow.up")
                    }
                }
            }
        }
    }
}

private func iosPillarAccent(_ pillar: WritingPillar) -> Color {
    MVTheme.accent
}

private func iosConfidenceColor(_ confidence: WritingConfidence) -> Color {
    switch confidence {
    case .fumbled: return MVTheme.warmAmber
    case .gotIt: return .secondary
    case .automatic: return MVTheme.accent
    }
}
