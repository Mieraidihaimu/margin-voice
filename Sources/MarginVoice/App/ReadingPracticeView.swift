import AppKit
import Charts
import MarginVoiceCore
import SwiftUI
import UniformTypeIdentifiers

struct ReadingPracticeView: View {
    @ObservedObject var readingState: ReadingPracticeState
    @ObservedObject var pacerEngine: ReadingPacerEngine
    let whisperState: WhisperPipelineState

    @State private var isPasteSheetPresented: Bool = false
    @State private var pasteTitle: String = ""
    @State private var pasteBody: String = ""
    @State private var chapterPickerPassage: ReadingPassage?
    @State private var showSourceReview: Bool = false

    init(readingState: ReadingPracticeState, whisperState: WhisperPipelineState) {
        self.readingState = readingState
        self.pacerEngine = readingState.pacerEngine
        self.whisperState = whisperState
    }

    var body: some View {
        Group {
            if let session = readingState.activeSession {
                activeSessionView(session)
            } else {
                lobbyView
            }
        }
        .background(Color(nsColor: .textBackgroundColor))
        .sheet(isPresented: $isPasteSheetPresented) {
            pasteSheet
        }
        .sheet(item: $chapterPickerPassage) { passage in
            chapterPickerSheet(for: passage)
        }
        .alert(
            "Reading Speed Training",
            isPresented: Binding(
                get: { readingState.errorMessage != nil },
                set: { if !$0 { readingState.errorMessage = nil } }
            )
        ) {
            Button("OK", role: .cancel) {
                readingState.errorMessage = nil
            }
        } message: {
            Text(readingState.errorMessage ?? "")
        }
    }

    // MARK: - Lobby

    private var lobbyView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                headerSection

                if let status = readingState.statusMessage {
                    statusBanner(status)
                }

                modeAndPacerControlsCard

                statsAndChartSection

                passageFilterBar

                passagesSection

                if !readingState.overview.recentAttempts.isEmpty {
                    recentAttemptsSection
                }
            }
            .padding(28)
            .frame(maxWidth: 1100, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .searchable(
            text: $readingState.searchText,
            prompt: "Search reading passages, topics, or concepts..."
        )
    }

    private var headerSection: some View {
        HStack(alignment: .top, spacing: 16) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Reading Speed & Comprehension")
                    .font(.largeTitle.bold())
                Text("Train visual fixation and rapid recall: Paced Read → Immediate Lock → Comprehension & Oral Summary.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            HStack(spacing: 10) {
                Button {
                    isPasteSheetPresented = true
                } label: {
                    Label("Paste Text", systemImage: "doc.on.clipboard")
                }

                Button {
                    openImportPanel()
                } label: {
                    Label("Import PDF / MD", systemImage: "doc.badge.plus")
                }
                .buttonStyle(.borderedProminent)
            }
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
                readingState.statusMessage = nil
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

    private var modeAndPacerControlsCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Training Mode & Pacer")
                    .font(.headline)
                Spacer()
                if let profile = readingState.overview.profilesByMode[readingState.selectedMode] {
                    HStack(spacing: 10) {
                        if let baseline = profile.baselineWPM {
                            Text("Baseline \(Int(baseline.rounded())) WPM")
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                        if profile.consecutivePassStreak > 0 {
                            Text("Pass Streak \(profile.consecutivePassStreak)/2")
                                .font(.caption.weight(.semibold))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(Color.teal.opacity(0.15), in: Capsule())
                                .foregroundStyle(.teal)
                        }
                    }
                }
            }

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 185), spacing: 10)], spacing: 10) {
                ForEach(ReadingMode.allCases) { mode in
                    let isSelected = readingState.selectedMode == mode
                    Button {
                        readingState.selectedMode = mode
                    } label: {
                        VStack(alignment: .leading, spacing: 5) {
                            HStack(spacing: 6) {
                                Image(systemName: mode.systemImage)
                                    .foregroundStyle(isSelected ? Color.teal : .secondary)
                                Text(mode.displayName)
                                    .font(.subheadline.weight(.semibold))
                            }
                            Text(mode.subtitle)
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                                .lineLimit(2)
                                .multilineTextAlignment(.leading)
                        }
                        .padding(12)
                        .frame(maxWidth: .infinity, minHeight: 74, alignment: .topLeading)
                        .background(
                            isSelected ? Color.teal.opacity(0.12) : Color(nsColor: .controlBackgroundColor),
                            in: RoundedRectangle(cornerRadius: 10)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 10)
                                .strokeBorder(isSelected ? Color.teal : Color.secondary.opacity(0.18), lineWidth: isSelected ? 1.5 : 1)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }

            Divider()

            HStack(spacing: 24) {
                if readingState.selectedMode.usesAdaptiveSpeed {
                    HStack(spacing: 10) {
                        Text("Target WPM")
                            .font(.subheadline.weight(.medium))
                        Stepper(
                            "\(readingState.targetWPM) WPM",
                            value: $readingState.targetWPM,
                            in: ReadingPacerMath.minWPM...ReadingPacerMath.maxWPM,
                            step: 15
                        )
                        .monospacedDigit()
                    }
                } else {
                    Text("Unpaced stopwatch mode — read naturally at full comprehension.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                HStack(spacing: 10) {
                    Text("Chunk Size")
                        .font(.subheadline.weight(.medium))
                    if readingState.selectedMode.locksSingleWord {
                        Text("1 word (ORP locked)")
                            .font(.caption.weight(.semibold))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(Color.teal.opacity(0.14), in: Capsule())
                            .foregroundStyle(.teal)
                    } else {
                        Picker("Chunk Size", selection: $readingState.chunkSize) {
                            ForEach(1...4, id: \.self) { count in
                                Text("\(count) \(count == 1 ? "word" : "words")").tag(count)
                            }
                        }
                        .labelsHidden()
                        .frame(width: 110)

                        Picker("Grouping", selection: $readingState.chunkingStrategy) {
                            ForEach(ChunkingStrategy.allCases) { strategy in
                                Text(strategy.displayName).tag(strategy)
                            }
                        }
                        .labelsHidden()
                        .pickerStyle(.segmented)
                        .frame(width: 165)
                        .help(readingState.chunkingStrategy.subtitle)
                    }
                }

                Toggle("Punctuation pauses", isOn: $readingState.punctuationPausesEnabled)
                    .toggleStyle(.switch)
                    .controlSize(.small)
                    .help("Slow down slightly at commas (1.4x), periods (1.8x), and paragraph breaks (2.2x).")

                Spacer()
            }
        }
        .padding(16)
        .background(Color(nsColor: .windowBackgroundColor), in: RoundedRectangle(cornerRadius: 14))
        .overlay(
            RoundedRectangle(cornerRadius: 14)
                .strokeBorder(Color.secondary.opacity(0.16), lineWidth: 1)
        )
    }

    private var statsAndChartSection: some View {
        let ov = readingState.overview
        return HStack(alignment: .top, spacing: 16) {
            VStack(spacing: 10) {
                HStack(spacing: 10) {
                    metricTile(
                        title: "Best Effective WPM",
                        value: ov.bestEffectiveWPM > 0 ? "\(Int(ov.bestEffectiveWPM.rounded()))" : "—",
                        subtitle: "Raw WPM × Recall",
                        tint: .teal
                    )
                    metricTile(
                        title: "Avg Comprehension",
                        value: ov.totalDrills > 0 ? "\(Int((ov.averageComprehension * 100).rounded()))%" : "—",
                        subtitle: "Target ≥ 80%",
                        tint: .indigo
                    )
                }
                HStack(spacing: 10) {
                    metricTile(
                        title: "Drills Completed",
                        value: "\(ov.totalDrills)",
                        subtitle: "1–3 min bursts",
                        tint: .orange
                    )
                    metricTile(
                        title: "Mode Target",
                        value: "\(readingState.targetWPM)",
                        subtitle: readingState.selectedMode.shortLabel + " WPM",
                        tint: .blue
                    )
                }
            }
            .frame(width: 340)

            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Effective WPM & Comprehension Trend")
                        .font(.subheadline.weight(.semibold))
                    Spacer()
                    Text("eWPM = Raw WPM × Recall")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }

                if ov.trendPoints.isEmpty {
                    ContentUnavailableView(
                        "No Drills Yet",
                        systemImage: "chart.line.uptrend.xyaxis",
                        description: Text("Complete a passage drill to plot your Effective WPM trajectory.")
                    )
                    .frame(height: 150)
                } else {
                    Chart {
                        ForEach(ov.trendPoints) { pt in
                            LineMark(
                                x: .value("Drill", pt.index),
                                y: .value("Raw WPM", pt.rawWPM),
                                series: .value("Metric", "Raw WPM")
                            )
                            .foregroundStyle(Color.secondary.opacity(0.45))
                            .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [4, 4]))

                            LineMark(
                                x: .value("Drill", pt.index),
                                y: .value("Effective WPM", pt.effectiveWPM),
                                series: .value("Metric", "Effective WPM")
                            )
                            .foregroundStyle(.teal)
                            .lineStyle(StrokeStyle(lineWidth: 2.5))

                            PointMark(
                                x: .value("Drill", pt.index),
                                y: .value("Effective WPM", pt.effectiveWPM)
                            )
                            .foregroundStyle(pt.comprehensionScore >= 0.80 ? Color.teal : Color.orange)
                        }
                    }
                    .chartYAxisLabel("WPM")
                    .frame(height: 150)
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity)
            .background(Color(nsColor: .windowBackgroundColor), in: RoundedRectangle(cornerRadius: 14))
            .overlay(
                RoundedRectangle(cornerRadius: 14)
                    .strokeBorder(Color.secondary.opacity(0.16), lineWidth: 1)
            )
        }
    }

    private func metricTile(title: String, value: String, subtitle: String, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.title2.bold().monospacedDigit())
                .foregroundStyle(tint)
            Text(subtitle)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(nsColor: .windowBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(Color.secondary.opacity(0.16), lineWidth: 1)
        )
    }

    private var passageFilterBar: some View {
        HStack(spacing: 8) {
            Text("Passages")
                .font(.title3.bold())
            Spacer()
            Button("All") {
                readingState.difficultyFilter = nil
            }
            .buttonStyle(.bordered)
            .tint(readingState.difficultyFilter == nil ? .teal : .secondary)

            ForEach(1...5, id: \.self) { level in
                Button("L\(level)") {
                    readingState.difficultyFilter = level
                }
                .buttonStyle(.bordered)
                .tint(readingState.difficultyFilter == level ? .teal : .secondary)
            }
        }
    }

    @ViewBuilder
    private var passagesSection: some View {
        let passages = readingState.filteredPassages
        if passages.isEmpty {
            ContentUnavailableView(
                "No Matching Passages",
                systemImage: "magnifyingglass",
                description: Text("Try clearing your search or selecting All difficulty levels.")
            )
            .frame(maxWidth: .infinity)
            .padding(.vertical, 32)
        } else {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 310), spacing: 14)], spacing: 14) {
                ForEach(passages) { passage in
                    passageCard(passage)
                }
            }
        }
    }

    private func passageCard(_ passage: ReadingPassage) -> some View {
        let chapters = readingState.chapters(for: passage)
        let estMins = max(1, Int((Double(passage.wordCount) / Double(max(120, readingState.targetWPM))).rounded(.up)))
        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(passage.category.uppercased())
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(.secondary)
                    Text(passage.title)
                        .font(.headline)
                        .lineLimit(2)
                }
                Spacer()
                difficultyDots(level: passage.difficulty)
            }

            HStack(spacing: 10) {
                Label("\(passage.wordCount)w · ~\(estMins)m", systemImage: "text.word.spacing")
                if !passage.questions.isEmpty {
                    Label("\(passage.questions.count) Qs", systemImage: "checklist")
                } else {
                    Label("Oral Recall", systemImage: "mic")
                }
                if chapters.count > 1 {
                    Label("\(chapters.count) parts", systemImage: "rectangle.stack")
                }
            }
            .font(.caption)
            .foregroundStyle(.secondary)

            if !passage.expectedConcepts.isEmpty {
                Text(passage.expectedConcepts.prefix(4).joined(separator: " · "))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 2)

            HStack {
                if passage.source != .builtIn {
                    Button(role: .destructive) {
                        readingState.deleteImportedPassage(passage)
                    } label: {
                        Image(systemName: "trash")
                    }
                    .buttonStyle(.borderless)
                }
                Spacer()
                if chapters.count > 1 {
                    Button("Choose Part") {
                        chapterPickerPassage = passage
                    }
                    .buttonStyle(.bordered)
                } else {
                    Button {
                        showSourceReview = false
                        readingState.startDrill(passage: passage, chapterIndex: 0)
                    } label: {
                        Label("Start Drill", systemImage: "play.fill")
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.teal)
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, minHeight: 155, alignment: .leading)
        .background(Color(nsColor: .windowBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(Color.secondary.opacity(0.16), lineWidth: 1)
        )
    }

    private func difficultyDots(level: Int) -> some View {
        let tint = difficultyColor(level)
        return HStack(spacing: 3) {
            ForEach(1...5, id: \.self) { idx in
                Circle()
                    .fill(idx <= level ? tint : Color.secondary.opacity(0.22))
                    .frame(width: 6, height: 6)
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(tint.opacity(0.12), in: Capsule())
        .help("Difficulty Level \(level) of 5")
    }

    private var recentAttemptsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Recent Reading Drills")
                .font(.title3.bold())

            ForEach(readingState.overview.recentAttempts.prefix(8)) { attempt in
                let title = readingState.allPassages.first(where: { $0.id == attempt.passageID })?.title ?? attempt.passageID
                HStack(spacing: 14) {
                    Image(systemName: attempt.mode.systemImage)
                        .foregroundStyle(.teal)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(title)
                            .font(.subheadline.weight(.medium))
                        Text("\(attempt.mode.displayName) · \(attempt.createdAt.formatted(date: .abbreviated, time: .shortened))")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 2) {
                        Text("\(Int(attempt.effectiveWPM.rounded())) eWPM")
                            .font(.subheadline.bold().monospacedDigit())
                            .foregroundStyle(.teal)
                        Text("Raw \(Int(attempt.rawWPM.rounded())) · \(Int((attempt.comprehensionScore * 100).rounded()))% recall")
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(12)
                .background(Color(nsColor: .windowBackgroundColor), in: RoundedRectangle(cornerRadius: 10))
                .overlay(
                    RoundedRectangle(cornerRadius: 10)
                        .strokeBorder(Color.secondary.opacity(0.14), lineWidth: 1)
                )
            }
        }
    }

    // MARK: - Active Session (Reading / Testing / Results)

    @ViewBuilder
    private func activeSessionView(_ session: ReadingActiveSession) -> some View {
        switch session.stage {
        case .reading:
            activeReaderCanvas(session)
        case .testing:
            comprehensionGateView(session)
        case .results:
            resultsView(session)
        }
    }

    private func activeReaderCanvas(_ session: ReadingActiveSession) -> some View {
        VStack(spacing: 0) {
            ProgressView(value: session.mode == .baselineFreeRead ? 0 : pacerEngine.progressFraction)
                .progressViewStyle(.linear)
                .tint(.teal)

            HStack {
                Button {
                    readingState.closeActiveDrill()
                } label: {
                    Label("Exit", systemImage: "xmark")
                }
                .buttonStyle(.borderless)

                Spacer()

                Text(session.chapter.title)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)

                Spacer()

                Text(session.mode.displayName)
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(Color.teal.opacity(0.12), in: Capsule())
                    .foregroundStyle(.teal)
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 12)

            Divider()

            if session.mode.usesRSVPStage {
                rsvpCanvas(session)
            } else {
                guidedParagraphCanvas(session)
            }

            Divider()

            HStack(spacing: 16) {
                if session.mode != .baselineFreeRead {
                    Button {
                        pacerEngine.togglePause()
                    } label: {
                        Label(pacerEngine.isPaused ? "Resume" : "Pause", systemImage: pacerEngine.isPaused ? "play.fill" : "pause.fill")
                    }
                    .buttonStyle(.bordered)

                    Button {
                        pacerEngine.rewindOneSentence()
                    } label: {
                        Label("Rewind Sentence", systemImage: "backward.frame")
                    }
                    .buttonStyle(.bordered)

                    HStack(spacing: 6) {
                        Button("-25") { pacerEngine.adjustWPM(by: -25) }
                            .buttonStyle(.bordered)
                        Text("\(pacerEngine.targetWPM) WPM")
                            .font(.caption.monospacedDigit().weight(.semibold))
                            .frame(width: 72)
                        Button("+25") { pacerEngine.adjustWPM(by: 25) }
                            .buttonStyle(.bordered)
                    }
                }

                Spacer()

                Text("Space: Pause · ←: Rewind · ↑/↓: ±25 WPM · Esc: Exit")
                    .font(.caption2)
                    .foregroundStyle(.secondary)

                Button {
                    pacerEngine.finishEarly()
                } label: {
                    Label("Done Reading", systemImage: "checkmark.circle.fill")
                }
                .buttonStyle(.borderedProminent)
                .tint(.teal)
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 14)
        }
        .focusable()
        .onKeyPress(.space) {
            if session.mode != .baselineFreeRead {
                pacerEngine.togglePause()
                return .handled
            }
            return .ignored
        }
        .onKeyPress(.leftArrow) {
            if session.mode != .baselineFreeRead {
                pacerEngine.rewindOneSentence()
                return .handled
            }
            return .ignored
        }
        .onKeyPress(.upArrow) {
            if session.mode != .baselineFreeRead {
                pacerEngine.adjustWPM(by: 25)
                return .handled
            }
            return .ignored
        }
        .onKeyPress(.downArrow) {
            if session.mode != .baselineFreeRead {
                pacerEngine.adjustWPM(by: -25)
                return .handled
            }
            return .ignored
        }
        .onKeyPress(.escape) {
            readingState.closeActiveDrill()
            return .handled
        }
    }

    private func rsvpCanvas(_ session: ReadingActiveSession) -> some View {
        let chunk = pacerEngine.currentChunk
        let text = chunk?.text ?? ""
        let orpIdx = chunk?.orpIndex ?? 0
        let isSingleWord = session.mode == .singleWordORP

        return VStack(spacing: 22) {
            Spacer()

            VStack(spacing: 0) {
                ZStack {
                    Rectangle()
                        .fill(Color.secondary.opacity(0.22))
                        .frame(height: 1)
                    Rectangle()
                        .fill(Color.orange)
                        .frame(width: 3, height: 14)
                }
                .frame(width: 600)

                Group {
                    if isSingleWord {
                        fixedReticleSingleWord(text, orpIndex: orpIdx)
                            .font(.system(size: 46, weight: .semibold, design: .rounded))
                    } else {
                        rsvpFormattedText(text, orpIndex: orpIdx)
                            .font(.system(size: 36, weight: .medium, design: .rounded))
                            .minimumScaleFactor(0.75)
                            .lineLimit(1)
                    }
                }
                .padding(.horizontal, 28)
                .frame(width: 600, height: 112)
                .background(Color(nsColor: .windowBackgroundColor))

                ZStack {
                    Rectangle()
                        .fill(Color.secondary.opacity(0.22))
                        .frame(height: 1)
                    Rectangle()
                        .fill(Color.orange)
                        .frame(width: 3, height: 14)
                }
                .frame(width: 600)
            }
            .clipShape(RoundedRectangle(cornerRadius: 18))
            .overlay(
                RoundedRectangle(cornerRadius: 18)
                    .strokeBorder(Color.secondary.opacity(0.22), lineWidth: 1)
            )
            .shadow(color: .black.opacity(0.06), radius: 14, y: 4)

            if pacerEngine.isPaused {
                Label("Paused — press Space to resume", systemImage: "pause.circle.fill")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.orange)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 6)
                    .background(Color.orange.opacity(0.12), in: Capsule())
            } else {
                Text(isSingleWord ? "Lock your gaze on the orange focal letter" : "Absorb the phrase around the focal letter without inner speech")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func fixedReticleSingleWord(_ text: String, orpIndex: Int) -> some View {
        let chars = Array(text)
        let safeIdx = chars.isEmpty ? 0 : min(max(0, orpIndex), chars.count - 1)
        let prefix = chars.isEmpty ? "" : String(chars[..<safeIdx])
        let focal = chars.isEmpty ? "" : String(chars[safeIdx])
        let suffix = safeIdx + 1 < chars.count ? String(chars[(safeIdx + 1)...]) : ""

        return HStack(spacing: 0) {
            Text(prefix)
                .foregroundStyle(.primary)
                .frame(maxWidth: .infinity, alignment: .trailing)
                .lineLimit(1)
            Text(focal)
                .foregroundStyle(.orange)
                .bold()
            Text(suffix)
                .foregroundStyle(.primary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .lineLimit(1)
        }
    }

    private func rsvpFormattedText(_ text: String, orpIndex: Int) -> Text {
        guard !text.isEmpty else { return Text("") }
        let chars = Array(text)
        let safeIdx = min(max(0, orpIndex), chars.count - 1)
        let prefix = String(chars[..<safeIdx])
        let focal = String(chars[safeIdx])
        let suffix = safeIdx + 1 < chars.count ? String(chars[(safeIdx + 1)...]) : ""

        return Text(prefix).foregroundColor(.primary)
            + Text(focal).foregroundColor(.orange).bold()
            + Text(suffix).foregroundColor(.primary)
    }

    private func guidedParagraphCanvas(_ session: ReadingActiveSession) -> some View {
        let activeChunk = pacerEngine.currentChunk
        let chunksByBlock = Dictionary(grouping: session.chunks, by: \.blockID)

        return ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    ForEach(session.blocks) { block in
                        let blockChunks = chunksByBlock[block.stableKey] ?? []
                        blockAttributedView(
                            block: block,
                            blockChunks: blockChunks,
                            activeChunkID: activeChunk?.id,
                            mode: session.mode
                        )
                        .id(block.stableKey)
                    }
                }
                .padding(.horizontal, 40)
                .padding(.vertical, 32)
                .frame(maxWidth: 740, alignment: .leading)
                .frame(maxWidth: .infinity)
            }
            .onChange(of: activeChunk?.blockID) { _, newBlockID in
                if let newBlockID {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        proxy.scrollTo(newBlockID, anchor: .center)
                    }
                }
            }
        }
    }

    private func blockAttributedView(
        block: ReaderBlock,
        blockChunks: [TextChunk],
        activeChunkID: Int?,
        mode: ReadingMode
    ) -> some View {
        Group {
            if blockChunks.isEmpty || mode == .baselineFreeRead {
                Text(block.text)
                    .font(block.kind == .heading ? .title2.bold() : .system(size: 19, weight: .regular))
                    .lineSpacing(7)
            } else {
                Text(buildAttributedBlock(block: block, blockChunks: blockChunks, activeChunkID: activeChunkID, mode: mode))
                    .font(block.kind == .heading ? .title2.bold() : .system(size: 19, weight: .regular))
                    .lineSpacing(7)
            }
        }
    }

    private func buildAttributedBlock(
        block: ReaderBlock,
        blockChunks: [TextChunk],
        activeChunkID: Int?,
        mode: ReadingMode
    ) -> AttributedString {
        var result = AttributedString()
        for (idx, chunk) in blockChunks.enumerated() {
            var segment = AttributedString(idx == 0 ? chunk.text : " " + chunk.text)
            if let activeID = activeChunkID {
                if chunk.id == activeID {
                    segment.backgroundColor = Color.teal.opacity(0.24)
                    segment.foregroundColor = .primary
                } else if chunk.id < activeID {
                    segment.foregroundColor = Color.primary.opacity(0.42)
                } else if mode == .skimSprint && !chunk.isSkimAnchor {
                    segment.foregroundColor = Color.primary.opacity(0.32)
                } else {
                    segment.foregroundColor = .primary
                }
            }
            result.append(segment)
        }
        return result
    }

    // MARK: - Comprehension & Voice-Recall Gate

    private func comprehensionGateView(_ session: ReadingActiveSession) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Comprehension Check")
                            .font(.title.bold())
                        Text("Passage locked to verify genuine encoding · \(session.chapter.title)")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button("Cancel Drill", role: .cancel) {
                        readingState.closeActiveDrill()
                    }
                }

                if !session.passage.questions.isEmpty {
                    ForEach(Array(session.passage.questions.enumerated()), id: \.element.id) { idx, question in
                        mcqCard(index: idx + 1, question: question, selected: session.selectedMCQAnswers[question.id])
                    }

                    DisclosureGroup(
                        isExpanded: Binding(
                            get: { session.includeOralRecallOnBuiltIn },
                            set: { _ in readingState.toggleBuiltInOralRecall() }
                        )
                    ) {
                        oralRecallSection(session)
                            .padding(.top, 10)
                    } label: {
                        Label("Optional: Add 30s WhisperKit Oral Recall (30% weight)", systemImage: "mic.badge.plus")
                            .font(.subheadline.weight(.semibold))
                    }
                    .padding(14)
                    .background(Color(nsColor: .windowBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
                } else {
                    oralRecallSection(session)
                }

                HStack {
                    Spacer()
                    Button {
                        readingState.submitTestAndFinish()
                    } label: {
                        Label("Score & Finish Drill", systemImage: "checkmark.seal.fill")
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .tint(.teal)
                    .disabled(readingState.isRecording || readingState.isTranscribing)
                }
            }
            .padding(28)
            .frame(maxWidth: 820, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
    }

    private func mcqCard(index: Int, question: ComprehensionQuestion, selected: Int?) -> some View {
        let letters = ["A", "B", "C", "D", "E"]
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Q\(index) · \(question.kind.label)")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.teal)
                Spacer()
            }
            Text(question.prompt)
                .font(.headline)

            ForEach(Array(question.options.enumerated()), id: \.offset) { optIdx, option in
                let isSelected = selected == optIdx
                let badge = letters.indices.contains(optIdx) ? letters[optIdx] : "\(optIdx + 1)"
                Button {
                    readingState.selectMCQOption(questionId: question.id, optionIndex: optIdx)
                } label: {
                    HStack(spacing: 10) {
                        Text(badge)
                            .font(.caption.bold())
                            .frame(width: 24, height: 24)
                            .background(
                                isSelected ? Color.teal : Color.secondary.opacity(0.16),
                                in: Circle()
                            )
                            .foregroundStyle(isSelected ? .white : .primary)
                        Text(option)
                            .multilineTextAlignment(.leading)
                        Spacer()
                    }
                    .padding(10)
                    .background(
                        isSelected ? Color.teal.opacity(0.12) : Color(nsColor: .controlBackgroundColor),
                        in: RoundedRectangle(cornerRadius: 8)
                    )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(16)
        .background(Color(nsColor: .windowBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(Color.secondary.opacity(0.16), lineWidth: 1)
        )
    }

    private func oralRecallSection(_ session: ReadingActiveSession) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 6) {
                Text("WhisperKit Oral Summary")
                    .font(.headline)
                Text("Explain the main argument and key supporting points in your own words (up to 45s).")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                HStack(spacing: 14) {
                    Button {
                        if readingState.isRecording {
                            readingState.stopOralRecallRecording()
                        } else {
                            readingState.startOralRecallRecording()
                        }
                    } label: {
                        Label(
                            readingState.isRecording ? "Stop Recording (\(Int(readingState.recordingElapsed))s)" : "Record Oral Recall",
                            systemImage: readingState.isRecording ? "stop.circle.fill" : "mic.circle.fill"
                        )
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(readingState.isRecording ? .red : .teal)
                    .disabled(readingState.isTranscribing)

                    if readingState.isRecording {
                        HStack(spacing: 3) {
                            ForEach(Array(readingState.waveformLevels.enumerated()), id: \.offset) { _, level in
                                RoundedRectangle(cornerRadius: 2)
                                    .fill(Color.teal)
                                    .frame(width: 3, height: max(4, CGFloat(level) * 26))
                            }
                        }
                    } else if readingState.isTranscribing {
                        ProgressView()
                            .controlSize(.small)
                        Text("Transcribing locally with WhisperKit...")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else {
                        Text(whisperState.statusText)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.top, 4)

                TextEditor(
                    text: Binding(
                        get: { readingState.activeSession?.oralTranscript ?? "" },
                        set: { newVal in
                            readingState.activeSession?.oralTranscript = newVal
                        }
                    )
                )
                .font(.body)
                .frame(minHeight: 90)
                .padding(8)
                .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 8))
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .strokeBorder(Color.secondary.opacity(0.2), lineWidth: 1)
                )
            }
            .padding(16)
            .background(Color(nsColor: .windowBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .strokeBorder(Color.secondary.opacity(0.16), lineWidth: 1)
            )

            VStack(alignment: .leading, spacing: 12) {
                Text("3-Point Self-Audit Rubric (40% weight)")
                    .font(.headline)

                ForEach(SelfAuditCriterion.allCases) { criterion in
                    HStack(alignment: .center, spacing: 12) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(criterion.title)
                                .font(.subheadline.weight(.semibold))
                            Text(criterion.prompt)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Picker(
                            criterion.title,
                            selection: Binding(
                                get: { session.selfAuditRatings[criterion] ?? .partial },
                                set: { readingState.setSelfAuditRating($0, for: criterion) }
                            )
                        ) {
                            ForEach(SelfAuditRating.allCases) { rating in
                                Text(rating.label).tag(rating)
                            }
                        }
                        .labelsHidden()
                        .pickerStyle(.segmented)
                        .frame(width: 210)
                    }
                }
            }
            .padding(16)
            .background(Color(nsColor: .windowBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .strokeBorder(Color.secondary.opacity(0.16), lineWidth: 1)
            )
        }
    }

    // MARK: - Results & Anchor Review

    private func resultsView(_ session: ReadingActiveSession) -> some View {
        let attempt = session.completedAttempt
        let eWPM = Int((attempt?.effectiveWPM ?? 0).rounded())
        let rawWPM = Int((attempt?.rawWPM ?? session.rawWPM).rounded())
        let compPct = Int(((attempt?.comprehensionScore ?? 0) * 100).rounded())

        return ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Drill Complete")
                            .font(.largeTitle.bold())
                        Text("\(session.chapter.title) · \(session.mode.displayName)")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button("Back to Lobby") {
                        readingState.closeActiveDrill()
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.teal)
                }

                HStack(spacing: 18) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("EFFECTIVE WPM")
                            .font(.caption.bold())
                            .foregroundStyle(.teal)
                        Text("\(eWPM)")
                            .font(.system(size: 46, weight: .bold, design: .rounded).monospacedDigit())
                            .foregroundStyle(.teal)
                        if let adj = session.adaptiveAdjustment {
                            Text(adj.badgeText)
                                .font(.caption.weight(.semibold))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 4)
                                .background(Color.teal.opacity(0.14), in: Capsule())
                                .foregroundStyle(.teal)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    Divider().frame(height: 80)

                    VStack(alignment: .leading, spacing: 6) {
                        Text("Raw Speed: \(rawWPM) WPM")
                            .font(.headline.monospacedDigit())
                        Text("Comprehension: \(compPct)%")
                            .font(.headline.monospacedDigit())
                            .foregroundStyle(compPct >= 80 ? .teal : .orange)
                        Text("Active Time: \(Int(session.readingDurationSeconds.rounded()))s")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(20)
                .background(Color(nsColor: .windowBackgroundColor), in: RoundedRectangle(cornerRadius: 16))
                .overlay(
                    RoundedRectangle(cornerRadius: 16)
                        .strokeBorder(Color.teal.opacity(0.35), lineWidth: 1.5)
                )

                if !session.passage.questions.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Question Breakdown")
                            .font(.title3.bold())
                        ForEach(Array(session.passage.questions.enumerated()), id: \.element.id) { idx, q in
                            let chosen = session.selectedMCQAnswers[q.id]
                            let isCorrect = chosen == q.correctIndex
                            VStack(alignment: .leading, spacing: 6) {
                                HStack {
                                    Image(systemName: isCorrect ? "checkmark.circle.fill" : "xmark.circle.fill")
                                        .foregroundStyle(isCorrect ? .teal : .orange)
                                    Text("Q\(idx + 1): \(q.prompt)")
                                        .font(.subheadline.weight(.semibold))
                                }
                                Text("Answer: \(q.options[q.correctIndex]) — \(q.explanation)")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            .padding(12)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Color(nsColor: .windowBackgroundColor), in: RoundedRectangle(cornerRadius: 10))
                        }
                    }
                }

                if let oral = session.oralEvaluation,
                   (!oral.matchedConcepts.isEmpty || !oral.missedConcepts.isEmpty) {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Concept Recall (tap any concept to jump to source block)")
                            .font(.title3.bold())

                        FlowLayout(spacing: 8) {
                            ForEach(oral.matchedConcepts, id: \.self) { concept in
                                Button {
                                    showSourceReview = true
                                    readingState.inspectConcept(concept)
                                } label: {
                                    Label(concept, systemImage: "checkmark")
                                        .font(.caption.weight(.medium))
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 5)
                                        .background(Color.teal.opacity(0.16), in: Capsule())
                                        .foregroundStyle(.teal)
                                }
                                .buttonStyle(.plain)
                            }
                            ForEach(oral.missedConcepts, id: \.self) { concept in
                                Button {
                                    showSourceReview = true
                                    readingState.inspectConcept(concept)
                                } label: {
                                    Label(concept, systemImage: "magnifyingglass")
                                        .font(.caption.weight(.medium))
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 5)
                                        .background(Color.orange.opacity(0.16), in: Capsule())
                                        .foregroundStyle(.orange)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }

                DisclosureGroup("Review Source Passage", isExpanded: $showSourceReview) {
                    ScrollViewReader { proxy in
                        VStack(alignment: .leading, spacing: 12) {
                            ForEach(session.blocks) { block in
                                let isHighlighted = session.inspectedBlockKey == block.stableKey
                                Text(block.text)
                                    .font(block.kind == .heading ? .headline : .body)
                                    .padding(10)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .background(
                                        isHighlighted ? Color.orange.opacity(0.16) : Color.clear,
                                        in: RoundedRectangle(cornerRadius: 8)
                                    )
                                    .id(block.stableKey)
                            }
                        }
                        .padding(.top, 8)
                        .onChange(of: session.inspectedBlockKey) { _, newKey in
                            if let newKey {
                                withAnimation {
                                    proxy.scrollTo(newKey, anchor: .center)
                                }
                            }
                        }
                    }
                }
                .padding(14)
                .background(Color(nsColor: .windowBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
            }
            .padding(28)
            .frame(maxWidth: 880, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
    }

    // MARK: - Sheets & Helpers

    private var pasteSheet: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Paste Article or Notes")
                .font(.title2.bold())
            TextField("Title (optional)", text: $pasteTitle)
                .textFieldStyle(.roundedBorder)
            TextEditor(text: $pasteBody)
                .font(.body)
                .frame(minHeight: 220)
                .padding(6)
                .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 8))
            HStack {
                Spacer()
                Button("Cancel") { isPasteSheetPresented = false }
                Button("Add Passage") {
                    if readingState.importPastedText(pasteBody, title: pasteTitle) != nil {
                        pasteTitle = ""
                        pasteBody = ""
                        isPasteSheetPresented = false
                    }
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .padding(22)
        .frame(width: 520)
    }

    private func chapterPickerSheet(for passage: ReadingPassage) -> some View {
        let chapters = readingState.chapters(for: passage)
        return VStack(alignment: .leading, spacing: 14) {
            Text(passage.title)
                .font(.title3.bold())
            Text("Split into ~400-word segments so you test comprehension every 1–2 minutes.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            ScrollView {
                VStack(spacing: 8) {
                    ForEach(chapters) { chapter in
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(chapter.title)
                                    .font(.subheadline.weight(.medium))
                                Text("\(chapter.wordCount) words")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Button("Start") {
                                chapterPickerPassage = nil
                                showSourceReview = false
                                readingState.startDrill(passage: passage, chapterIndex: chapter.index)
                            }
                            .buttonStyle(.borderedProminent)
                        }
                        .padding(10)
                        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 8))
                    }
                }
            }
            .frame(maxHeight: 300)
            HStack {
                Spacer()
                Button("Close") { chapterPickerPassage = nil }
            }
        }
        .padding(22)
        .frame(width: 460)
    }

    private func openImportPanel() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.pdf, .plainText, UTType(filenameExtension: "md") ?? .plainText]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        if panel.runModal() == .OK, let url = panel.url {
            readingState.importFile(at: url)
        }
    }

    private func difficultyColor(_ level: Int) -> Color {
        switch level {
        case 1...2: return .teal
        case 3: return .blue
        default: return .orange
        }
    }
}

private struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? 600
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x + size.width > maxWidth && x > 0 {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
        return CGSize(width: maxWidth, height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        var y = bounds.minY
        var rowHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x + size.width > bounds.maxX && x > bounds.minX {
                x = bounds.minX
                y += rowHeight + spacing
                rowHeight = 0
            }
            subview.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}
