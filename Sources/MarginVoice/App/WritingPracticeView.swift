import AppKit
import Charts
import MarginVoiceCore
import SwiftUI
import UniformTypeIdentifiers

struct WritingPracticeView: View {
    @ObservedObject var practiceState: WritingPracticeState
    let whisperState: WhisperPipelineState

    @State private var inspectedAttempt: WritingAttempt?
    @State private var textDrillStartedAt: Date?

    var body: some View {
        Group {
            if let active = practiceState.activeBite {
                activeWorkspace(active)
            } else {
                overviewView
            }
        }
        .background(Color(nsColor: .textBackgroundColor))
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
        .sheet(item: $inspectedAttempt) { attempt in
            MacWritingAttemptDetailSheet(
                attempt: attempt,
                practiceState: practiceState,
                onCopyMarkdown: { copyMarkdown(for: attempt) },
                onExportMarkdown: { exportMarkdown(for: attempt) }
            )
        }
    }

    // MARK: - Overview Mode

    private var overviewView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                headerSection

                if let status = practiceState.statusMessage {
                    statusBanner(status)
                }

                if let upNext = practiceState.overview.upNext {
                    upNextHeroCard(upNext)
                }

                statsAndTrendSection

                pillarFilterBar

                groupedCatalogSection

                if !practiceState.overview.recentAttempts.isEmpty {
                    recentAttemptsSection
                }
            }
            .padding(28)
            .frame(maxWidth: 1100, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .searchable(
            text: $practiceState.searchText,
            prompt: "Search writing frameworks (e.g. BLUF, SCQA, story, trade-off)..."
        )
    }

    private var headerSection: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Small Bite Writing Practice")
                    .font(.largeTitle.bold())
                Text("2-minute voice or quick-text drills: Contrast Model → 60s Constrained Drill → Binary Rubric Self-Audit.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Toggle("Keep drill audio", isOn: $practiceState.keepPracticeAudio)
                .toggleStyle(.switch)
                .controlSize(.small)
                .help("By default, raw drill audio is deleted after WhisperKit transcribes it.")
        }
    }

    private func statusBanner(_ message: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(.teal)
            Text(message)
                .font(.subheadline.weight(.medium))
            Spacer()
            Button {
                practiceState.statusMessage = nil
            } label: {
                Image(systemName: "xmark")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(Color.teal.opacity(0.1), in: RoundedRectangle(cornerRadius: 10))
    }

    private func upNextHeroCard(_ item: WritingUpNextItem) -> some View {
        let accent = pillarAccent(item.bite.pillar)
        return VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .center, spacing: 10) {
                Label(item.reason.badgeText, systemImage: "bolt.fill")
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(accent.opacity(0.16), in: Capsule())
                    .foregroundStyle(accent)

                Text(item.bite.pillar.displayName)
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Spacer()

                Text("\(item.recommendedDrill.targetSeconds)s voice · \(item.recommendedDrill.minSentences)–\(item.recommendedDrill.maxSentences) sentences")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }

            HStack(alignment: .center, spacing: 18) {
                Image(systemName: item.bite.iconName)
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(accent)
                    .frame(width: 48, height: 48)
                    .background(accent.opacity(0.14), in: RoundedRectangle(cornerRadius: 12))

                VStack(alignment: .leading, spacing: 4) {
                    Text(item.bite.title)
                        .font(.title2.bold())
                    Text(item.bite.mentalModel)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Text("Drill: \(item.recommendedDrill.title) — \(item.recommendedDrill.audience)")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.primary.opacity(0.85))
                        .padding(.top, 2)
                }

                Spacer(minLength: 12)

                Button {
                    textDrillStartedAt = Date()
                    practiceState.startBite(item.bite, drill: item.recommendedDrill)
                } label: {
                    Label("Start 2-Min Bite", systemImage: "play.fill")
                        .font(.headline)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                }
                .buttonStyle(.borderedProminent)
                .tint(accent)
            }
        }
        .padding(20)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(accent.opacity(0.06))
                .overlay(
                    RoundedRectangle(cornerRadius: 16)
                        .strokeBorder(accent.opacity(0.25), lineWidth: 1)
                )
        )
    }

    private var statsAndTrendSection: some View {
        let ov = practiceState.overview
        return HStack(alignment: .top, spacing: 14) {
            statTile(
                title: "Sharp Frameworks",
                value: "\(ov.sharpCount)/\(ov.totalBites)",
                subtitle: "Leitner box 2+",
                tint: .teal
            )
            statTile(
                title: "Reviews Due",
                value: "\(ov.dueCount)",
                subtitle: ov.dueCount == 0 ? "All caught up" : "Ready now",
                tint: ov.dueCount > 0 ? .orange : .secondary
            )
            statTile(
                title: "Completed Drills",
                value: "\(ov.totalAttempts)",
                subtitle: ov.totalAttempts > 0
                    ? "Avg rubric \(Int((ov.averageRubricScore * 100).rounded()))%"
                    : "Start your first bite",
                tint: .indigo
            )

            if ov.trendPoints.count >= 2 {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Rubric Accuracy Trend")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    Chart(ov.trendPoints) { point in
                        AreaMark(
                            x: .value("Drill", point.index),
                            y: .value("Score", point.rubricScore * 100)
                        )
                        .foregroundStyle(Color.teal.opacity(0.18))
                        LineMark(
                            x: .value("Drill", point.index),
                            y: .value("Score", point.rubricScore * 100)
                        )
                        .foregroundStyle(Color.teal)
                        .interpolationMethod(.catmullRom)
                    }
                    .chartYScale(domain: 0...100)
                    .chartXAxis(.hidden)
                    .chartYAxis {
                        AxisMarks(values: [0, 50, 100]) { val in
                            AxisValueLabel {
                                if let v = val.as(Int.self) {
                                    Text("\(v)%").font(.caption2)
                                }
                            }
                        }
                    }
                    .frame(height: 54)
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
            }
        }
    }

    private func statTile(title: String, value: String, subtitle: String, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            Text(value)
                .font(.title2.bold().monospacedDigit())
                .foregroundStyle(tint)
            Text(subtitle)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
    }

    private var pillarFilterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                pillarChip(title: "All Pillars", isSelected: practiceState.selectedPillarFilter == nil) {
                    practiceState.selectedPillarFilter = nil
                }
                ForEach(WritingPillar.allCases) { pillar in
                    pillarChip(
                        title: pillar.displayName,
                        isSelected: practiceState.selectedPillarFilter == pillar
                    ) {
                        practiceState.selectedPillarFilter = pillar
                    }
                }
            }
        }
    }

    private func pillarChip(title: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(isSelected ? .semibold : .regular))
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(
                    isSelected ? Color.accentColor : Color(nsColor: .controlBackgroundColor),
                    in: Capsule()
                )
                .foregroundStyle(isSelected ? .white : .primary)
        }
        .buttonStyle(.plain)
    }

    private var groupedCatalogSection: some View {
        let bites = practiceState.filteredBites
        return Group {
            if bites.isEmpty {
                ContentUnavailableView(
                    "No Matching Frameworks",
                    systemImage: "magnifyingglass",
                    description: Text("Try clearing the search query or selecting All Pillars.")
                )
                .padding(.vertical, 32)
            } else {
                VStack(alignment: .leading, spacing: 22) {
                    ForEach(WritingPillar.allCases) { pillar in
                        let pillarBites = bites.filter { $0.pillar == pillar }
                        if !pillarBites.isEmpty {
                            VStack(alignment: .leading, spacing: 10) {
                                HStack(spacing: 8) {
                                    Image(systemName: pillar.systemImage)
                                        .foregroundStyle(pillarAccent(pillar))
                                    Text(pillar.displayName)
                                        .font(.title3.bold())
                                    Text("· \(pillar.subtitle)")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }

                                LazyVGrid(columns: [GridItem(.adaptive(minimum: 320), spacing: 14)], spacing: 14) {
                                    ForEach(pillarBites) { bite in
                                        biteCard(bite)
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    private func biteCard(_ bite: WritingBite) -> some View {
        let accent = pillarAccent(bite.pillar)
        let mastery = practiceState.overview.masteryByBiteId[bite.id]
        let isDue = mastery?.isDue() ?? false

        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: bite.iconName)
                    .font(.headline)
                    .foregroundStyle(accent)
                    .frame(width: 32, height: 32)
                    .background(accent.opacity(0.14), in: RoundedRectangle(cornerRadius: 8))

                VStack(alignment: .leading, spacing: 2) {
                    Text(bite.title)
                        .font(.headline)
                    Text("\(bite.drills.count) drills · \(bite.rubricCriteria.count) rubric checks")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                if isDue {
                    Text("Due")
                        .font(.caption2.weight(.bold))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Color.orange.opacity(0.18), in: Capsule())
                        .foregroundStyle(.orange)
                } else {
                    Text(mastery?.tierLabel ?? "New")
                        .font(.caption2.weight(.semibold))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Color.secondary.opacity(0.12), in: Capsule())
                        .foregroundStyle(mastery?.isSharp == true ? .teal : .secondary)
                }
            }

            Text(bite.mentalModel)
                .font(.subheadline)
                .foregroundStyle(.primary.opacity(0.9))
                .fixedSize(horizontal: false, vertical: true)

            HStack {
                if let mastery, mastery.attemptsCount > 0 {
                    Text("\(mastery.attemptsCount)x · Last \(Int((mastery.lastRubricScore * 100).rounded()))%")
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.secondary)
                } else {
                    Text("Not practiced yet")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button {
                    textDrillStartedAt = Date()
                    practiceState.startBite(bite)
                } label: {
                    Label("Practice", systemImage: "play.circle.fill")
                        .font(.subheadline.weight(.medium))
                }
                .buttonStyle(.bordered)
                .tint(accent)
                .controlSize(.small)
            }
        }
        .padding(16)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 14))
        .overlay(
            RoundedRectangle(cornerRadius: 14)
                .strokeBorder(isDue ? Color.orange.opacity(0.35) : Color.primary.opacity(0.06), lineWidth: 1)
        )
    }

    private var recentAttemptsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Recent Drills")
                .font(.title3.bold())

            VStack(spacing: 8) {
                ForEach(practiceState.overview.recentAttempts) { attempt in
                    let bite = WritingCatalog.bite(withId: attempt.biteId)
                    let scorePct = Int((attempt.rubricScore * 100).rounded())
                    HStack(spacing: 12) {
                        Image(systemName: attempt.inputMode == .voice ? "mic.fill" : "keyboard")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                            .frame(width: 28, height: 28)
                            .background(Color.secondary.opacity(0.12), in: Circle())

                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 8) {
                                Text(bite?.title ?? attempt.biteId)
                                    .font(.subheadline.weight(.semibold))
                                Text("· \(attempt.confidence.title)")
                                    .font(.caption)
                                    .foregroundStyle(confidenceColor(attempt.confidence))
                                Text("· \(scorePct)% rubric")
                                    .font(.caption.monospacedDigit())
                                    .foregroundStyle(.secondary)
                            }
                            Text(attempt.transcript)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }

                        Spacer()

                        Text(attempt.createdAt, style: .relative)
                            .font(.caption2)
                            .foregroundStyle(.secondary)

                        if attempt.audioFilename != nil {
                            Button {
                                practiceState.togglePlayback(for: attempt)
                            } label: {
                                Image(systemName: practiceState.playingAttemptId == attempt.id ? "stop.fill" : "play.fill")
                            }
                            .buttonStyle(.borderless)
                            .help("Play recorded clip")
                        }

                        Button {
                            copyMarkdown(for: attempt)
                        } label: {
                            Image(systemName: "doc.on.doc")
                        }
                        .buttonStyle(.borderless)
                        .help("Copy Markdown")

                        Button {
                            inspectedAttempt = attempt
                        } label: {
                            Image(systemName: "chevron.right")
                        }
                        .buttonStyle(.borderless)
                    }
                    .padding(12)
                    .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 10))
                    .contentShape(Rectangle())
                    .onTapGesture {
                        inspectedAttempt = attempt
                    }
                    .contextMenu {
                        Button("Inspect Attempt") {
                            inspectedAttempt = attempt
                        }
                        Button("Copy Markdown") {
                            copyMarkdown(for: attempt)
                        }
                        Button("Export Markdown...") {
                            exportMarkdown(for: attempt)
                        }
                        Divider()
                        Button("Delete Attempt", role: .destructive) {
                            practiceState.deleteAttempt(attempt)
                        }
                    }
                }
            }
        }
    }

    // MARK: - Active Split Workspace

    private func activeWorkspace(_ active: WritingActiveBite) -> some View {
        let accent = pillarAccent(active.bite.pillar)
        return VStack(spacing: 0) {
            activeTopBar(active, accent: accent)
            Divider()
            HStack(spacing: 0) {
                leftModelAndScenarioPane(active, accent: accent)
                    .frame(minWidth: 380, idealWidth: 440, maxWidth: 520)
                Divider()
                rightCaptureAndAuditPane(active, accent: accent)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .background {
            activeKeyboardShortcuts(active)
        }
    }

    private func activeTopBar(_ active: WritingActiveBite, accent: Color) -> some View {
        HStack(spacing: 16) {
            Button {
                practiceState.closeActiveBite()
            } label: {
                Label("All Frameworks", systemImage: "chevron.left")
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
            .disabled(practiceState.isRecording || practiceState.isTranscribing)

            Spacer()

            HStack(spacing: 10) {
                ForEach(WritingBiteStage.allCases, id: \.rawValue) { stage in
                    let isCurrent = active.stage == stage
                    let isDone = active.stage.rawValue > stage.rawValue
                    HStack(spacing: 6) {
                        Text("\(stage.rawValue + 1)")
                            .font(.caption2.bold().monospacedDigit())
                            .frame(width: 20, height: 20)
                            .background(
                                isCurrent ? accent : (isDone ? Color.teal : Color.secondary.opacity(0.2)),
                                in: Circle()
                            )
                            .foregroundStyle(isCurrent || isDone ? .white : .secondary)
                        Text(stage.title)
                            .font(.subheadline.weight(isCurrent ? .semibold : .regular))
                            .foregroundStyle(isCurrent ? .primary : .secondary)
                    }
                    if stage != .audit {
                        Image(systemName: "chevron.right")
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                    }
                }
            }

            Spacer()

            Menu {
                ForEach(active.bite.drills) { drill in
                    Button {
                        practiceState.selectDrill(drill)
                    } label: {
                        HStack {
                            Text(drill.title)
                            if drill.id == active.drill.id {
                                Image(systemName: "checkmark")
                            }
                        }
                    }
                }
            } label: {
                Label("Scenario: \(active.drill.title)", systemImage: "arrow.triangle.2.circlepath")
                    .font(.caption.weight(.medium))
            }
            .menuStyle(.borderlessButton)
            .fixedSize()
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private func leftModelAndScenarioPane(_ active: WritingActiveBite, accent: Color) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(active.bite.pillar.displayName.uppercased())
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(accent)
                    Text(active.bite.title)
                        .font(.title2.bold())
                    Text(active.bite.mentalModel)
                        .font(.subheadline.weight(.medium))
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(accent.opacity(0.1), in: RoundedRectangle(cornerRadius: 10))
                }

                VStack(alignment: .leading, spacing: 8) {
                    Label("When to use: \(active.bite.whenToUse)", systemImage: "checkmark.seal")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Label("Avoid: \(active.bite.antiPattern)", systemImage: "exclamationmark.triangle")
                        .font(.caption)
                        .foregroundStyle(.orange)
                }

                // Contrast Card: auto-collapses during drill so user doesn't copy-read
                contrastExampleSection(active, accent: accent)

                // Drill Scenario Card
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Label("Drill Scenario", systemImage: "target")
                            .font(.headline)
                            .foregroundStyle(accent)
                        Spacer()
                        Button("Swap") {
                            practiceState.cycleNextDrill()
                        }
                        .buttonStyle(.borderless)
                        .font(.caption)
                    }

                    Text(active.drill.prompt)
                        .font(.body.weight(.medium))
                        .fixedSize(horizontal: false, vertical: true)

                    HStack(spacing: 12) {
                        Label(active.drill.audience, systemImage: "person.2")
                        Label("\(active.drill.targetSeconds)s cap", systemImage: "timer")
                        Label("\(active.drill.minSentences)–\(active.drill.maxSentences) sentences", systemImage: "text.alignleft")
                    }
                    .font(.caption2)
                    .foregroundStyle(.secondary)

                    if let cue = active.drill.starterCue {
                        Divider()
                        Toggle("Show Starter Cue", isOn: Binding(
                            get: { active.showStarterCue },
                            set: { newValue in
                                practiceState.activeBite?.showStarterCue = newValue
                            }
                        ))
                        .toggleStyle(.switch)
                        .controlSize(.mini)

                        if active.showStarterCue {
                            Text("“\(cue)”")
                                .font(.callout.italic())
                                .foregroundStyle(.secondary)
                                .padding(10)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(Color.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 8))
                        }
                    }
                }
                .padding(14)
                .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .strokeBorder(accent.opacity(0.25), lineWidth: 1)
                )
            }
            .padding(20)
        }
    }

    @ViewBuilder
    private func contrastExampleSection(_ active: WritingActiveBite, accent: Color) -> some View {
        let shouldShow = active.stage == .learn || active.showExampleInDrill
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Contrast Example (Before → After)")
                    .font(.subheadline.weight(.semibold))
                Spacer()
                if active.stage != .learn {
                    Button(active.showExampleInDrill ? "Hide" : "Reveal") {
                        practiceState.activeBite?.showExampleInDrill.toggle()
                    }
                    .buttonStyle(.borderless)
                    .font(.caption)
                }
            }

            if shouldShow {
                VStack(alignment: .leading, spacing: 8) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("BEFORE · RAMBLING")
                            .font(.caption2.bold())
                            .foregroundStyle(.orange)
                        Text(active.bite.beforeExample)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.orange.opacity(0.08), in: RoundedRectangle(cornerRadius: 8))

                    VStack(alignment: .leading, spacing: 6) {
                        Text("AFTER · STRUCTURED")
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
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(accent.opacity(0.06), in: RoundedRectangle(cornerRadius: 8))
                }
            } else {
                Text("Hidden during drill so you structure it from memory.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(14)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
    }

    private func rightCaptureAndAuditPane(_ active: WritingActiveBite, accent: Color) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                switch active.stage {
                case .learn:
                    learnReadyCard(active, accent: accent)
                case .drill:
                    drillCaptureCard(active, accent: accent)
                case .audit:
                    rubricAuditCard(active, accent: accent)
                }
            }
            .padding(24)
            .frame(maxWidth: 680, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
    }

    private func learnReadyCard(_ active: WritingActiveBite, accent: Color) -> some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Step 1 · Internalize the Structure")
                .font(.title3.bold())
            Text("Scan the Before → After example on the left, review the drill scenario, then deliver your take under a \(active.drill.targetSeconds)-second cap.")
                .font(.subheadline)
                .foregroundStyle(.secondary)

            HStack(spacing: 12) {
                Button {
                    textDrillStartedAt = Date()
                    practiceState.advanceToDrill(inputMode: .voice)
                } label: {
                    Label("Start Voice Drill (⌘↩)", systemImage: "mic.fill")
                        .font(.headline)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 6)
                }
                .buttonStyle(.borderedProminent)
                .tint(accent)

                Button {
                    textDrillStartedAt = Date()
                    practiceState.advanceToDrill(inputMode: .text)
                } label: {
                    Label("Type Instead", systemImage: "keyboard")
                        .font(.subheadline.weight(.medium))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 6)
                }
                .buttonStyle(.bordered)
            }
        }
        .padding(22)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 14))
    }

    private func drillCaptureCard(_ active: WritingActiveBite, accent: Color) -> some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                Text("Step 2 · Constrained Drill")
                    .font(.title3.bold())
                Spacer()
                Picker("Input Mode", selection: Binding(
                    get: { active.inputMode },
                    set: { mode in
                        if !practiceState.isRecording, !practiceState.isTranscribing {
                            practiceState.activeBite?.inputMode = mode
                        }
                    }
                )) {
                    Text("Voice").tag(WritingInputMode.voice)
                    Text("Quick Text").tag(WritingInputMode.text)
                }
                .pickerStyle(.segmented)
                .frame(width: 190)
                .disabled(practiceState.isRecording || practiceState.isTranscribing)
            }

            if active.inputMode == .voice {
                voiceDrillView(active, accent: accent)
            } else {
                textDrillView(active, accent: accent)
            }
        }
        .padding(22)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 14))
    }

    private func voiceDrillView(_ active: WritingActiveBite, accent: Color) -> some View {
        let target = max(1, active.drill.targetSeconds)
        let remaining = max(0, Double(target) - practiceState.recordingElapsed)
        let progress = min(1.0, practiceState.recordingElapsed / Double(target))

        return VStack(spacing: 20) {
            ZStack {
                Circle()
                    .stroke(Color.secondary.opacity(0.18), lineWidth: 10)
                Circle()
                    .trim(from: 0, to: progress)
                    .stroke(
                        practiceState.isRecording ? Color.red : accent,
                        style: StrokeStyle(lineWidth: 10, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
                    .animation(.linear(duration: 0.1), value: progress)

                VStack(spacing: 4) {
                    Text(formatClock(remaining))
                        .font(.system(size: 32, weight: .bold, design: .rounded).monospacedDigit())
                    Text(practiceState.isRecording ? "Recording" : (practiceState.isTranscribing ? "Transcribing" : "\(target)s cap"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(width: 150, height: 150)

            // Live Waveform Strip
            HStack(spacing: 4) {
                ForEach(Array(practiceState.waveformLevels.enumerated()), id: \.offset) { _, level in
                    Capsule()
                        .fill(practiceState.isRecording ? Color.red : accent.opacity(0.4))
                        .frame(width: 5, height: max(6, CGFloat(level) * 44))
                        .animation(.easeOut(duration: 0.08), value: level)
                }
            }
            .frame(height: 48)

            if practiceState.isTranscribing {
                HStack(spacing: 8) {
                    ProgressView()
                        .controlSize(.small)
                    Text("Transcribing on-device with WhisperKit...")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            } else {
                HStack(spacing: 14) {
                    Button {
                        practiceState.toggleVoiceRecording()
                    } label: {
                        Label(
                            practiceState.isRecording ? "Stop & Transcribe (⌘R)" : "Record Take (⌘R)",
                            systemImage: practiceState.isRecording ? "stop.circle.fill" : "mic.circle.fill"
                        )
                        .font(.headline)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(practiceState.isRecording ? .red : accent)

                    Button("Back to Model") {
                        practiceState.returnToModel()
                    }
                    .buttonStyle(.bordered)
                    .disabled(practiceState.isRecording)
                }
            }

            Text(whisperState.statusText)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
    }

    private func textDrillView(_ active: WritingActiveBite, accent: Color) -> some View {
        let sentences = WritingScheduler.sentenceCount(in: active.draftText)
        let words = WritingScheduler.wordCount(in: active.draftText)
        let inTarget = sentences >= active.drill.minSentences && sentences <= active.drill.maxSentences

        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Aim for \(active.drill.minSentences)–\(active.drill.maxSentences) tight sentences.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Text("\(sentences) sentences · \(words) words")
                    .font(.caption.monospacedDigit().weight(.semibold))
                    .foregroundStyle(inTarget ? .teal : .secondary)
            }

            TextEditor(text: Binding(
                get: { active.draftText },
                set: { practiceState.activeBite?.draftText = $0 }
            ))
            .font(.body)
            .scrollContentBackground(.hidden)
            .padding(10)
            .frame(minHeight: 160)
            .background(Color(nsColor: .textBackgroundColor), in: RoundedRectangle(cornerRadius: 10))
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .strokeBorder(Color.secondary.opacity(0.2), lineWidth: 1)
            )

            HStack {
                Button("Back to Model") {
                    practiceState.returnToModel()
                }
                .buttonStyle(.bordered)
                Spacer()
                Button {
                    let elapsed = textDrillStartedAt.map { Date().timeIntervalSince($0) } ?? 30
                    practiceState.submitTextDrill(elapsedSeconds: elapsed)
                } label: {
                    Label("Run Rubric Audit (⌘↩)", systemImage: "checklist")
                }
                .buttonStyle(.borderedProminent)
                .tint(accent)
                .disabled(active.draftText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
    }

    private func rubricAuditCard(_ active: WritingActiveBite, accent: Color) -> some View {
        let scorePct = Int((active.currentRubricScore * 100).rounded())
        let passedCount = active.bite.rubricCriteria.filter { active.rubricResults[$0.id] == true }.count

        return VStack(alignment: .leading, spacing: 18) {
            HStack {
                Text("Step 3 · Rubric Self-Audit")
                    .font(.title3.bold())
                Spacer()
                Text("\(passedCount)/\(active.bite.rubricCriteria.count) Passed (\(scorePct)%)")
                    .font(.subheadline.monospacedDigit().weight(.bold))
                    .foregroundStyle(scorePct >= 75 ? .teal : .orange)
            }

            // Transcript box
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("YOUR RESPONSE")
                        .font(.caption2.bold())
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text("\(WritingScheduler.sentenceCount(in: active.transcript)) sentences · \(WritingScheduler.wordCount(in: active.transcript)) words")
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
                TextEditor(text: Binding(
                    get: { active.transcript },
                    set: { practiceState.activeBite?.transcript = $0 }
                ))
                .font(.body)
                .scrollContentBackground(.hidden)
                .padding(8)
                .frame(minHeight: 96, maxHeight: 150)
                .background(Color(nsColor: .textBackgroundColor), in: RoundedRectangle(cornerRadius: 8))
            }

            // Binary Rubric Checks (1..4 shortcuts)
            VStack(alignment: .leading, spacing: 8) {
                Text("Check each structural criterion (keys ⌘1–⌘\(active.bite.rubricCriteria.count)):")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)

                ForEach(Array(active.bite.rubricCriteria.enumerated()), id: \.element.id) { idx, item in
                    let isChecked = active.rubricResults[item.id] == true
                    Button {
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
                            Text("⌘\(idx + 1)")
                                .font(.caption2.monospacedDigit())
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Color.secondary.opacity(0.12), in: RoundedRectangle(cornerRadius: 4))
                                .foregroundStyle(.secondary)
                        }
                        .padding(10)
                        .background(
                            isChecked ? Color.teal.opacity(0.08) : Color(nsColor: .textBackgroundColor),
                            in: RoundedRectangle(cornerRadius: 8)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }

            TextField(
                "Optional micro-reflection: What would you tighten next time?",
                text: Binding(
                    get: { active.reflectionNote },
                    set: { practiceState.activeBite?.reflectionNote = $0 }
                )
            )
            .textFieldStyle(.roundedBorder)

            HStack {
                Button {
                    textDrillStartedAt = Date()
                    practiceState.retryDrill()
                } label: {
                    Label("Retry Take", systemImage: "arrow.counterclockwise")
                }
                .buttonStyle(.bordered)

                Button {
                    if let md = practiceState.activeBiteDraftMarkdown() {
                        copyTextToClipboard(md)
                        practiceState.statusMessage = "Copied Markdown draft to clipboard."
                    }
                } label: {
                    Label("Copy Markdown (⌘⇧C)", systemImage: "doc.on.doc")
                }
                .buttonStyle(.bordered)

                Spacer()
            }

            Divider()

            VStack(alignment: .leading, spacing: 10) {
                Text("Spaced Readiness — Save & Schedule Next Review")
                    .font(.subheadline.weight(.semibold))

                let currentBox = practiceState.overview.masteryByBiteId[active.bite.id]?.leitnerBox ?? 0
                HStack(spacing: 10) {
                    ForEach(WritingConfidence.allCases) { confidence in
                        let next = WritingScheduler.nextReview(currentBox: currentBox, confidence: confidence)
                        Button {
                            practiceState.completeAudit(confidence: confidence)
                        } label: {
                            VStack(spacing: 2) {
                                Text(confidence.title)
                                    .font(.headline)
                                Text("Review in \(next.intervalDays)d")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(confidenceColor(confidence))
                    }
                }
            }
        }
        .padding(22)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 14))
    }

    // MARK: - Keyboard Shortcuts

    private func activeKeyboardShortcuts(_ active: WritingActiveBite) -> some View {
        Group {
            Button("") {
                if active.stage == .drill, active.inputMode == .voice {
                    practiceState.toggleVoiceRecording()
                }
            }
            .keyboardShortcut("r", modifiers: .command)

            Button("") {
                switch active.stage {
                case .learn:
                    textDrillStartedAt = Date()
                    practiceState.advanceToDrill(inputMode: .voice)
                case .drill:
                    if active.inputMode == .voice {
                        if practiceState.isRecording {
                            practiceState.stopVoiceRecording()
                        } else {
                            practiceState.startVoiceRecording()
                        }
                    } else {
                        let elapsed = textDrillStartedAt.map { Date().timeIntervalSince($0) } ?? 30
                        practiceState.submitTextDrill(elapsedSeconds: elapsed)
                    }
                case .audit:
                    break
                }
            }
            .keyboardShortcut(.return, modifiers: .command)

            Button("") {
                if active.stage == .audit, let md = practiceState.activeBiteDraftMarkdown() {
                    copyTextToClipboard(md)
                    practiceState.statusMessage = "Copied Markdown draft to clipboard."
                }
            }
            .keyboardShortcut("c", modifiers: [.command, .shift])

            if active.stage == .audit {
                ForEach(Array(active.bite.rubricCriteria.prefix(4).enumerated()), id: \.element.id) { idx, item in
                    Button("") {
                        practiceState.toggleRubricItem(id: item.id)
                    }
                    .keyboardShortcut(KeyEquivalent(Character("\(idx + 1)")), modifiers: .command)
                }
            }
        }
        .frame(width: 0, height: 0)
        .opacity(0)
        .allowsHitTesting(false)
    }

    // MARK: - Helpers

    private func copyMarkdown(for attempt: WritingAttempt) {
        copyTextToClipboard(practiceState.markdown(for: attempt))
        practiceState.statusMessage = "Copied Markdown to clipboard."
    }

    private func exportMarkdown(for attempt: WritingAttempt) {
        let bite = WritingCatalog.bite(withId: attempt.biteId)
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.plainText]
        panel.nameFieldStringValue = WritingMarkdownExporter.suggestedFilename(for: attempt, bite: bite)
        if panel.runModal() == .OK, let url = panel.url {
            do {
                try practiceState.markdown(for: attempt).write(to: url, atomically: true, encoding: .utf8)
                practiceState.statusMessage = "Exported \(url.lastPathComponent)."
            } catch {
                practiceState.errorMessage = "Export failed: \(error.localizedDescription)"
            }
        }
    }

    private func copyTextToClipboard(_ string: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(string, forType: .string)
    }

    private func formatClock(_ seconds: TimeInterval) -> String {
        let total = max(0, Int(ceil(seconds)))
        return String(format: "%d:%02d", total / 60, total % 60)
    }

    private func pillarAccent(_ pillar: WritingPillar) -> Color {
        switch pillar {
        case .clarityPersuasion: return .indigo
        case .impromptuArgument: return .teal
        case .storytelling: return .purple
        case .technicalCrisp: return .blue
        }
    }

    private func confidenceColor(_ confidence: WritingConfidence) -> Color {
        switch confidence {
        case .fumbled: return .orange
        case .gotIt: return .blue
        case .automatic: return .teal
        }
    }
}

private struct MacWritingAttemptDetailSheet: View {
    let attempt: WritingAttempt
    @ObservedObject var practiceState: WritingPracticeState
    let onCopyMarkdown: () -> Void
    let onExportMarkdown: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let bite = WritingCatalog.bite(withId: attempt.biteId)
        let drill = bite?.drills.first { $0.id == attempt.drillId }
        let results = attempt.rubricResults

        VStack(alignment: .leading, spacing: 16) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(bite?.title ?? attempt.biteId)
                        .font(.title2.bold())
                    Text("\(attempt.inputMode.displayName) · \(Int(attempt.durationSeconds.rounded()))s · \(Int((attempt.rubricScore * 100).rounded()))% rubric · \(attempt.confidence.title)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button("Done") { dismiss() }
                    .keyboardShortcut(.cancelAction)
            }

            if let drill {
                VStack(alignment: .leading, spacing: 4) {
                    Text("DRILL PROMPT · \(drill.audience)")
                        .font(.caption2.bold())
                        .foregroundStyle(.secondary)
                    Text(drill.prompt)
                        .font(.subheadline)
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 8))
            }

            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text(attempt.transcript)
                        .font(.body)
                        .textSelection(.enabled)

                    if let criteria = bite?.rubricCriteria {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("RUBRIC CHECKS")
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
                }
            }

            HStack {
                if attempt.audioFilename != nil {
                    Button {
                        practiceState.togglePlayback(for: attempt)
                    } label: {
                        Label(
                            practiceState.playingAttemptId == attempt.id ? "Stop Audio" : "Play Audio",
                            systemImage: practiceState.playingAttemptId == attempt.id ? "stop.fill" : "play.fill"
                        )
                    }
                    .buttonStyle(.bordered)
                }

                Spacer()

                Button("Copy Markdown", action: onCopyMarkdown)
                    .buttonStyle(.bordered)
                Button("Export .md", action: onExportMarkdown)
                    .buttonStyle(.borderedProminent)
            }
        }
        .padding(22)
        .frame(width: 560, height: 480)
    }
}
