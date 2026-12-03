import Charts
import MarginVoiceCore
import SwiftUI
import UIKit

private enum IOSPracticeSegment: String, CaseIterable {
    case drills = "Drills"
    case history = "History"
}

struct IOSWritingPracticeView: View {
    @ObservedObject var practiceState: WritingPracticeState
    let whisperState: WhisperPipelineState

    @State private var segment: IOSPracticeSegment = .drills
    @State private var inspectedAttempt: WritingAttempt?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Picker("Section", selection: $segment) {
                    ForEach(IOSPracticeSegment.allCases, id: \.self) { seg in
                        Text(seg.rawValue).tag(seg)
                    }
                }
                .pickerStyle(.segmented)

                if let status = practiceState.statusMessage {
                    statusPill(status)
                }

                if segment == .drills {
                    drillsContent
                } else {
                    historyContent
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
        .searchable(
            text: $practiceState.searchText,
            placement: .navigationBarDrawer(displayMode: .automatic),
            prompt: "Search writing frameworks..."
        )
        .sheet(item: $inspectedAttempt) { attempt in
            IOSWritingAttemptSheet(attempt: attempt, practiceState: practiceState)
        }
        .alert(
            "Writing Practice",
            isPresented: Binding(
                get: { practiceState.errorMessage != nil },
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

    // MARK: - Drills Tab Content

    @ViewBuilder
    private var drillsContent: some View {
        masteryBar

        if practiceState.searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
           practiceState.selectedPillarFilter == nil,
           let upNext = practiceState.overview.upNext {
            upNextHeroCard(upNext)
        }

        pillarFilterBar

        let bites = practiceState.filteredBites
        if bites.isEmpty {
            ContentUnavailableView(
                "No Matching Frameworks",
                systemImage: "magnifyingglass",
                description: Text("Try clearing your search or selecting All.")
            )
            .padding(.vertical, 28)
        } else {
            ForEach(WritingPillar.allCases) { pillar in
                let pillarBites = bites.filter { $0.pillar == pillar }
                if !pillarBites.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 6) {
                            Image(systemName: pillar.systemImage)
                                .foregroundStyle(iosPillarAccent(pillar))
                            Text(pillar.displayName)
                                .font(.headline)
                        }
                        .padding(.top, 4)

                        ForEach(pillarBites) { bite in
                            biteRowCard(bite)
                        }
                    }
                }
            }
        }
    }

    private var masteryBar: some View {
        let ov = practiceState.overview
        return HStack(spacing: 10) {
            masteryPill(label: "Sharp", value: "\(ov.sharpCount)/\(ov.totalBites)", tint: .teal)
            masteryPill(label: "Due", value: "\(ov.dueCount)", tint: ov.dueCount > 0 ? .orange : .secondary)
            masteryPill(
                label: "Avg Rubric",
                value: ov.totalAttempts > 0 ? "\(Int((ov.averageRubricScore * 100).rounded()))%" : "—",
                tint: .indigo
            )
        }
    }

    private func masteryPill(label: String, value: String, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.secondary)
            Text(value)
                .font(.headline.monospacedDigit())
                .foregroundStyle(tint)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12))
    }

    private func upNextHeroCard(_ item: WritingUpNextItem) -> some View {
        let accent = iosPillarAccent(item.bite.pillar)
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label(item.reason.badgeText, systemImage: "bolt.fill")
                    .font(.caption.weight(.bold))
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(accent.opacity(0.16), in: Capsule())
                    .foregroundStyle(accent)

                Spacer()

                Text("\(item.recommendedDrill.targetSeconds)s bite")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }

            HStack(spacing: 12) {
                Image(systemName: item.bite.iconName)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(accent)
                    .frame(width: 42, height: 42)
                    .background(accent.opacity(0.14), in: RoundedRectangle(cornerRadius: 10))

                VStack(alignment: .leading, spacing: 3) {
                    Text(item.bite.title)
                        .font(.title3.bold())
                    Text(item.bite.mentalModel)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Text("Scenario: \(item.recommendedDrill.title)")
                .font(.caption.weight(.medium))
                .foregroundStyle(.primary.opacity(0.85))

            Button {
                UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                practiceState.startBite(item.bite, drill: item.recommendedDrill)
            } label: {
                Label("Start 2-Min Bite", systemImage: "play.fill")
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 4)
            }
            .buttonStyle(.borderedProminent)
            .tint(accent)
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(accent.opacity(0.08))
                .overlay(
                    RoundedRectangle(cornerRadius: 16)
                        .strokeBorder(accent.opacity(0.25), lineWidth: 1)
                )
        )
    }

    private var pillarFilterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                filterChip(title: "All", isSelected: practiceState.selectedPillarFilter == nil) {
                    practiceState.selectedPillarFilter = nil
                }
                ForEach(WritingPillar.allCases) { pillar in
                    filterChip(
                        title: pillar.displayName,
                        isSelected: practiceState.selectedPillarFilter == pillar
                    ) {
                        practiceState.selectedPillarFilter = pillar
                    }
                }
            }
        }
    }

    private func filterChip(title: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.caption.weight(isSelected ? .semibold : .regular))
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(
                    isSelected ? Color.accentColor : Color(.secondarySystemGroupedBackground),
                    in: Capsule()
                )
                .foregroundStyle(isSelected ? .white : .primary)
        }
        .buttonStyle(.plain)
    }

    private func biteRowCard(_ bite: WritingBite) -> some View {
        let accent = iosPillarAccent(bite.pillar)
        let mastery = practiceState.overview.masteryByBiteId[bite.id]
        let isDue = mastery?.isDue() ?? false

        return Button {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            practiceState.startBite(bite)
        } label: {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: bite.iconName)
                    .font(.headline)
                    .foregroundStyle(accent)
                    .frame(width: 34, height: 34)
                    .background(accent.opacity(0.14), in: RoundedRectangle(cornerRadius: 9))

                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text(bite.title)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.primary)
                        Spacer()
                        if isDue {
                            Text("Due")
                                .font(.caption2.weight(.bold))
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2)
                                .background(Color.orange.opacity(0.18), in: Capsule())
                                .foregroundStyle(.orange)
                        } else {
                            Text(mastery?.tierLabel ?? "New")
                                .font(.caption2.weight(.semibold))
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2)
                                .background(Color.secondary.opacity(0.14), in: Capsule())
                                .foregroundStyle(mastery?.isSharp == true ? .teal : .secondary)
                        }
                    }

                    Text(bite.mentalModel)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.leading)

                    if let mastery, mastery.attemptsCount > 0 {
                        Text("\(mastery.attemptsCount) drills · Last \(Int((mastery.lastRubricScore * 100).rounded()))%")
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14))
        }
        .buttonStyle(.plain)
    }

    // MARK: - History Segment

    @ViewBuilder
    private var historyContent: some View {
        let ov = practiceState.overview
        if ov.recentAttempts.isEmpty {
            ContentUnavailableView(
                "No Drills Yet",
                systemImage: "text.quote",
                description: Text("Complete your first 2-minute writing bite to track rubric accuracy over time.")
            )
            .padding(.top, 40)
        } else {
            if ov.trendPoints.count >= 2 {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Rubric Pass Rate Over Time")
                        .font(.subheadline.weight(.semibold))
                    Chart(ov.trendPoints) { point in
                        AreaMark(
                            x: .value("Drill", point.index),
                            y: .value("Score", point.rubricScore * 100)
                        )
                        .foregroundStyle(Color.teal.opacity(0.2))
                        LineMark(
                            x: .value("Drill", point.index),
                            y: .value("Score", point.rubricScore * 100)
                        )
                        .foregroundStyle(.teal)
                        .interpolationMethod(.catmullRom)
                    }
                    .chartYScale(domain: 0...100)
                    .chartXAxis(.hidden)
                    .frame(height: 110)
                }
                .padding(14)
                .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14))
            }

            VStack(alignment: .leading, spacing: 10) {
                Text("Recent Attempts")
                    .font(.headline)

                ForEach(ov.recentAttempts) { attempt in
                    let bite = WritingCatalog.bite(withId: attempt.biteId)
                    let pct = Int((attempt.rubricScore * 100).rounded())
                    Button {
                        inspectedAttempt = attempt
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: attempt.inputMode == .voice ? "mic.fill" : "keyboard")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                                .frame(width: 28, height: 28)
                                .background(Color.secondary.opacity(0.14), in: Circle())

                            VStack(alignment: .leading, spacing: 3) {
                                HStack {
                                    Text(bite?.title ?? attempt.biteId)
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(.primary)
                                    Spacer()
                                    Text("\(pct)% · \(attempt.confidence.title)")
                                        .font(.caption2.monospacedDigit().weight(.semibold))
                                        .foregroundStyle(iosConfidenceColor(attempt.confidence))
                                }
                                Text(attempt.transcript)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(2)
                                    .multilineTextAlignment(.leading)
                            }
                        }
                        .padding(12)
                        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12))
                    }
                    .buttonStyle(.plain)
                    .contextMenu {
                        Button("Inspect") { inspectedAttempt = attempt }
                        Button("Delete", role: .destructive) {
                            practiceState.deleteAttempt(attempt)
                        }
                    }
                }
            }
        }
    }

    private func statusPill(_ message: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(.teal)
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
        .padding(10)
        .background(Color.teal.opacity(0.12), in: RoundedRectangle(cornerRadius: 10))
    }
}

// MARK: - Focused Full-Screen Bite Flow

struct IOSWritingBiteFlowView: View {
    @ObservedObject var practiceState: WritingPracticeState
    let whisperState: WhisperPipelineState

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
                            Button(active.inputMode == .voice ? "Type instead" : "Use voice") {
                                practiceState.toggleInputMode()
                            }
                            .disabled(practiceState.isRecording || practiceState.isTranscribing)
                        }
                    }
                }
            }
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
                Text("Before (Rambling)")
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
                    practiceState.advanceToDrill(inputMode: .voice)
                } label: {
                    Label("Start \(active.drill.targetSeconds)s Voice Drill", systemImage: "mic.fill")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                }
                .buttonStyle(.borderedProminent)
                .tint(accent)

                Button {
                    textDrillStartedAt = Date()
                    practiceState.advanceToDrill(inputMode: .text)
                } label: {
                    Text("Practice with Quick Text")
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

                    HStack(spacing: 4) {
                        ForEach(Array(practiceState.waveformLevels.enumerated()), id: \.offset) { _, level in
                            Capsule()
                                .fill(practiceState.isRecording ? Color.red : accent.opacity(0.4))
                                .frame(width: 5, height: max(6, CGFloat(level) * 40))
                        }
                    }
                    .frame(height: 44)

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
                    }

                    Text(whisperState.statusText)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                .padding(.top, 8)
            } else {
                let sentences = WritingScheduler.sentenceCount(in: active.draftText)
                let words = WritingScheduler.wordCount(in: active.draftText)
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text("Target: \(active.drill.minSentences)–\(active.drill.maxSentences) sentences")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text("\(sentences) sentences · \(words) words")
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

private struct IOSWritingAttemptSheet: View {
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
    switch pillar {
    case .clarityPersuasion: return .indigo
    case .impromptuArgument: return .teal
    case .storytelling: return .purple
    case .technicalCrisp: return .blue
    }
}

private func iosConfidenceColor(_ confidence: WritingConfidence) -> Color {
    switch confidence {
    case .fumbled: return .orange
    case .gotIt: return .blue
    case .automatic: return .teal
    }
}
