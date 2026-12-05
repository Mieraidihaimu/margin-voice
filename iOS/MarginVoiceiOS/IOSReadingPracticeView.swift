import Charts
import MarginVoiceCore
import SwiftUI
import UIKit
import UniformTypeIdentifiers

private enum IOSReadingSegment: String, CaseIterable {
    case train = "Train"
    case progress = "Progress"
}

struct IOSReadingPracticeView: View {
    @ObservedObject var readingState: ReadingPracticeState
    let whisperState: WhisperPipelineState

    @State private var segment: IOSReadingSegment = .train
    @State private var isFileImporterPresented: Bool = false
    @State private var isPasteSheetPresented: Bool = false
    @State private var pasteTitle: String = ""
    @State private var pasteBody: String = ""
    @State private var chapterPickerPassage: ReadingPassage?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Picker("Section", selection: $segment) {
                    ForEach(IOSReadingSegment.allCases, id: \.self) { seg in
                        Text(seg.rawValue).tag(seg)
                    }
                }
                .pickerStyle(.segmented)

                if let status = readingState.statusMessage {
                    statusPill(status)
                }

                if segment == .train {
                    trainContent
                } else {
                    progressContent
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
        .background(Color(.systemGroupedBackground))
        .searchable(
            text: $readingState.searchText,
            placement: .navigationBarDrawer(displayMode: .automatic),
            prompt: "Search passages or concepts..."
        )
        .fileImporter(
            isPresented: $isFileImporterPresented,
            allowedContentTypes: [.pdf, .plainText, UTType(filenameExtension: "md") ?? .plainText],
            allowsMultipleSelection: false
        ) { result in
            switch result {
            case .success(let urls):
                guard let url = urls.first else { return }
                let didAccess = url.startAccessingSecurityScopedResource()
                defer {
                    if didAccess { url.stopAccessingSecurityScopedResource() }
                }
                readingState.importFile(at: url)
            case .failure(let error):
                readingState.errorMessage = error.localizedDescription
            }
        }
        .sheet(isPresented: $isPasteSheetPresented) {
            iosPasteSheet
        }
        .sheet(item: $chapterPickerPassage) { passage in
            iosChapterSheet(for: passage)
        }
        .alert(
            "Reading Training",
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

    // MARK: - Train Tab

    @ViewBuilder
    private var trainContent: some View {
        metricsStrip

        modeAndSettingsCard

        HStack(spacing: 10) {
            Button {
                isFileImporterPresented = true
            } label: {
                Label("Import PDF / MD", systemImage: "doc.badge.plus")
                    .font(.subheadline.weight(.medium))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 4)
            }
            .buttonStyle(.bordered)
            .tint(.primary)

            Button {
                isPasteSheetPresented = true
            } label: {
                Label("Paste Article", systemImage: "doc.on.clipboard")
                    .font(.subheadline.weight(.medium))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 4)
            }
            .buttonStyle(.bordered)
            .tint(.primary)
        }

        difficultyFilterRow

        let passages = readingState.filteredPassages
        if passages.isEmpty {
            ContentUnavailableView(
                "No Matching Passages",
                systemImage: "magnifyingglass",
                description: Text("Try clearing your search or selecting All difficulty levels.")
            )
            .padding(.vertical, 28)
        } else {
            VStack(spacing: 12) {
                ForEach(passages) { passage in
                    passageRowCard(passage)
                }
            }
        }
    }

    private var metricsStrip: some View {
        let ov = readingState.overview
        return HStack(spacing: 10) {
            statPill(
                label: "Best eWPM",
                value: ov.bestEffectiveWPM > 0 ? "\(Int(ov.bestEffectiveWPM.rounded()))" : "—",
                tint: .teal
            )
            statPill(
                label: "Avg Recall",
                value: ov.totalDrills > 0 ? "\(Int((ov.averageComprehension * 100).rounded()))%" : "—",
                tint: .indigo
            )
            statPill(
                label: "Target WPM",
                value: "\(readingState.targetWPM)",
                tint: .orange
            )
        }
    }

    private func statPill(label: String, value: String, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label)
                .font(.caption2.weight(.medium))
                .foregroundStyle(.secondary)
            Text(value)
                .font(.title3.bold().monospacedDigit())
                .foregroundStyle(tint)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12))
    }

    private var modeAndSettingsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(ReadingMode.allCases) { mode in
                        let selected = readingState.selectedMode == mode
                        Button {
                            readingState.selectedMode = mode
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: mode.systemImage)
                                Text(mode.shortLabel)
                            }
                            .font(.caption.weight(.semibold))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(
                                selected ? Color.teal : Color(.tertiarySystemGroupedBackground),
                                in: Capsule()
                            )
                            .foregroundStyle(selected ? .white : .primary)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            Text(readingState.selectedMode.subtitle)
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            Divider()

            if readingState.selectedMode.usesAdaptiveSpeed {
                HStack {
                    Text("Speed")
                        .font(.subheadline.weight(.medium))
                    Spacer()
                    HStack(spacing: 8) {
                        Button {
                            readingState.targetWPM = ReadingPacerMath.clampedWPM(readingState.targetWPM - 15)
                        } label: {
                            Image(systemName: "minus")
                                .frame(width: 30, height: 28)
                        }
                        .buttonStyle(.bordered)

                        Text("\(readingState.targetWPM) WPM")
                            .font(.subheadline.bold().monospacedDigit())
                            .frame(minWidth: 74)

                        Button {
                            readingState.targetWPM = ReadingPacerMath.clampedWPM(readingState.targetWPM + 15)
                        } label: {
                            Image(systemName: "plus")
                                .frame(width: 30, height: 28)
                        }
                        .buttonStyle(.bordered)
                    }
                }
            }

            HStack {
                Text("Chunk Size")
                    .font(.subheadline.weight(.medium))
                Spacer()
                if readingState.selectedMode.locksSingleWord {
                    Text("1 word · ORP locked")
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Color.teal.opacity(0.14), in: Capsule())
                        .foregroundStyle(.teal)
                } else {
                    Picker("Chunk Size", selection: $readingState.chunkSize) {
                        ForEach(1...4, id: \.self) { count in
                            Text("\(count)w").tag(count)
                        }
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 170)
                }
            }

            if !readingState.selectedMode.locksSingleWord {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Phrase Grouping")
                            .font(.subheadline.weight(.medium))
                        Text(readingState.chunkingStrategy.subtitle)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Picker("Grouping", selection: $readingState.chunkingStrategy) {
                        ForEach(ChunkingStrategy.allCases) { strategy in
                            Text(strategy.displayName).tag(strategy)
                        }
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 170)
                }
            }

            Toggle("Punctuation pauses", isOn: $readingState.punctuationPausesEnabled)
                .font(.subheadline.weight(.medium))
                .tint(.teal)
        }
        .padding(14)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14))
    }

    private var difficultyFilterRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                filterChip(title: "All", isSelected: readingState.difficultyFilter == nil) {
                    readingState.difficultyFilter = nil
                }
                ForEach(1...5, id: \.self) { level in
                    filterChip(title: "L\(level)", isSelected: readingState.difficultyFilter == level) {
                        readingState.difficultyFilter = level
                    }
                }
            }
        }
    }

    private func filterChip(title: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.caption.weight(.semibold))
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(
                    isSelected ? Color.teal : Color(.secondarySystemGroupedBackground),
                    in: Capsule()
                )
                .foregroundStyle(isSelected ? .white : .primary)
        }
        .buttonStyle(.plain)
    }

    private func passageRowCard(_ passage: ReadingPassage) -> some View {
        let chapters = readingState.chapters(for: passage)
        let estMins = max(1, Int((Double(passage.wordCount) / Double(max(120, readingState.targetWPM))).rounded(.up)))

        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 8) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(passage.category.uppercased())
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(.secondary)
                    Text(passage.title)
                        .font(.headline)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer()
                difficultyDots(level: passage.difficulty)
            }

            HStack(spacing: 12) {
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
                Button {
                    if chapters.count > 1 {
                        chapterPickerPassage = passage
                    } else {
                        readingState.startDrill(passage: passage, chapterIndex: 0)
                    }
                } label: {
                    Label(chapters.count > 1 ? "Choose Part" : "Start Drill", systemImage: "play.fill")
                        .font(.subheadline.weight(.semibold))
                }
                .buttonStyle(.borderedProminent)
                .tint(.teal)
            }
        }
        .padding(14)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14))
    }

    private func difficultyDots(level: Int) -> some View {
        let tint: Color = level <= 2 ? .teal : (level == 3 ? .blue : .orange)
        return HStack(spacing: 3) {
            ForEach(1...5, id: \.self) { idx in
                Circle()
                    .fill(idx <= level ? tint : Color.secondary.opacity(0.22))
                    .frame(width: 5, height: 5)
            }
        }
        .padding(.horizontal, 7)
        .padding(.vertical, 4)
        .background(tint.opacity(0.12), in: Capsule())
    }

    // MARK: - Progress Tab

    @ViewBuilder
    private var progressContent: some View {
        let ov = readingState.overview

        VStack(alignment: .leading, spacing: 10) {
            Text("Effective WPM Trend")
                .font(.headline)
            if ov.trendPoints.isEmpty {
                ContentUnavailableView(
                    "No Drills Yet",
                    systemImage: "chart.line.uptrend.xyaxis",
                    description: Text("Complete a reading drill to track eWPM and comprehension.")
                )
                .padding(.vertical, 24)
            } else {
                Chart {
                    ForEach(ov.trendPoints) { pt in
                        LineMark(
                            x: .value("Drill", pt.index),
                            y: .value("Raw WPM", pt.rawWPM),
                            series: .value("Series", "Raw WPM")
                        )
                        .foregroundStyle(Color.secondary.opacity(0.45))
                        .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [4, 4]))

                        LineMark(
                            x: .value("Drill", pt.index),
                            y: .value("Effective WPM", pt.effectiveWPM),
                            series: .value("Series", "Effective WPM")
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
                .frame(height: 190)
            }
        }
        .padding(14)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14))

        if !ov.recentAttempts.isEmpty {
            Text("Recent Drills")
                .font(.headline)
                .padding(.top, 4)

            ForEach(ov.recentAttempts.prefix(12)) { attempt in
                let title = readingState.allPassages.first(where: { $0.id == attempt.passageID })?.title ?? attempt.passageID
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(title)
                            .font(.subheadline.weight(.medium))
                            .lineLimit(1)
                        Text("\(attempt.mode.displayName) · \(attempt.createdAt.formatted(date: .abbreviated, time: .shortened))")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 2) {
                        Text("\(Int(attempt.effectiveWPM.rounded())) eWPM")
                            .font(.subheadline.bold().monospacedDigit())
                            .foregroundStyle(.teal)
                        Text("\(Int(attempt.rawWPM.rounded())) raw · \(Int((attempt.comprehensionScore * 100).rounded()))%")
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(12)
                .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12))
            }
        }
    }

    private func statusPill(_ text: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(.teal)
            Text(text)
                .font(.caption.weight(.medium))
            Spacer()
            Button {
                readingState.statusMessage = nil
            } label: {
                Image(systemName: "xmark")
                    .font(.caption2)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Color.teal.opacity(0.12), in: RoundedRectangle(cornerRadius: 10))
    }

    private var iosPasteSheet: some View {
        NavigationStack {
            Form {
                Section("Title (Optional)") {
                    TextField("Article title", text: $pasteTitle)
                }
                Section("Passage Text / Markdown") {
                    TextEditor(text: $pasteBody)
                        .frame(minHeight: 220)
                }
            }
            .navigationTitle("Paste Article")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { isPasteSheetPresented = false }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add") {
                        if readingState.importPastedText(pasteBody, title: pasteTitle) != nil {
                            pasteTitle = ""
                            pasteBody = ""
                            isPasteSheetPresented = false
                        }
                    }
                }
            }
        }
    }

    private func iosChapterSheet(for passage: ReadingPassage) -> some View {
        let chapters = readingState.chapters(for: passage)
        return NavigationStack {
            List(chapters) { chapter in
                Button {
                    chapterPickerPassage = nil
                    readingState.startDrill(passage: passage, chapterIndex: chapter.index)
                } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(chapter.title)
                                .font(.subheadline.weight(.medium))
                            Text("\(chapter.wordCount) words")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Image(systemName: "play.circle.fill")
                            .foregroundStyle(.teal)
                    }
                }
            }
            .navigationTitle(passage.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { chapterPickerPassage = nil }
                }
            }
        }
    }
}

// MARK: - Full-Screen Active Drill Flow (iOS)

struct IOSReadingDrillFlowView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var readingState: ReadingPracticeState
    @ObservedObject var pacerEngine: ReadingPacerEngine
    let whisperState: WhisperPipelineState

    @State private var showSourceReview: Bool = false

    init(readingState: ReadingPracticeState, whisperState: WhisperPipelineState) {
        self.readingState = readingState
        self.pacerEngine = readingState.pacerEngine
        self.whisperState = whisperState
    }

    private func closeFlow() {
        readingState.closeActiveDrill()
        dismiss()
    }

    var body: some View {
        NavigationStack {
            Group {
                if let session = readingState.activeSession {
                    switch session.stage {
                    case .reading:
                        iosReadingCanvas(session)
                    case .testing:
                        iosTestingView(session)
                    case .results:
                        iosResultsView(session)
                    }
                } else {
                    Color.clear.onAppear { dismiss() }
                }
            }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        closeFlow()
                    } label: {
                        Label("Close", systemImage: "xmark")
                    }
                }
            }
            .alert(
                "Reading Training",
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
    }

    private func iosReadingCanvas(_ session: ReadingActiveSession) -> some View {
        VStack(spacing: 0) {
            ProgressView(value: session.mode == .baselineFreeRead ? 0 : pacerEngine.progressFraction)
                .progressViewStyle(.linear)
                .tint(.teal)

            Group {
                if session.mode.usesRSVPStage {
                    iosRSVPCanvas(session)
                } else {
                    iosGuidedParagraphCanvas(session)
                }
            }
            .contentShape(Rectangle())
            .onTapGesture {
                if session.mode != .baselineFreeRead {
                    pacerEngine.togglePause()
                }
            }
            .gesture(
                DragGesture(minimumDistance: 36)
                    .onEnded { value in
                        if value.translation.width < -36 && session.mode != .baselineFreeRead {
                            pacerEngine.rewindOneSentence()
                        }
                    }
            )

            // Compact bottom pill for live WPM adjustment & finish
            HStack(spacing: 10) {
                if session.mode != .baselineFreeRead {
                    Button {
                        pacerEngine.rewindOneSentence()
                    } label: {
                        Image(systemName: "backward.frame.fill")
                            .frame(width: 34, height: 34)
                    }
                    .buttonStyle(.bordered)

                    HStack(spacing: 6) {
                        Button("-25") { pacerEngine.adjustWPM(by: -25) }
                            .font(.caption.bold())
                        Text("\(pacerEngine.targetWPM)")
                            .font(.subheadline.bold().monospacedDigit())
                            .frame(minWidth: 38)
                        Button("+25") { pacerEngine.adjustWPM(by: 25) }
                            .font(.caption.bold())
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                    .background(Color(.secondarySystemGroupedBackground), in: Capsule())

                    Button {
                        pacerEngine.togglePause()
                    } label: {
                        Image(systemName: pacerEngine.isPaused ? "play.fill" : "pause.fill")
                            .frame(width: 34, height: 34)
                    }
                    .buttonStyle(.bordered)
                }

                Spacer()

                Button {
                    pacerEngine.finishEarly()
                } label: {
                    Text("Done")
                        .font(.subheadline.bold())
                }
                .buttonStyle(.borderedProminent)
                .tint(.teal)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(.ultraThinMaterial)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle(session.mode.displayName)
        .navigationBarTitleDisplayMode(.inline)
    }

    private func iosRSVPCanvas(_ session: ReadingActiveSession) -> some View {
        let chunk = pacerEngine.currentChunk
        let text = chunk?.text ?? ""
        let orpIdx = chunk?.orpIndex ?? 0
        let isSingleWord = session.mode == .singleWordORP

        return VStack(spacing: 20) {
            Spacer()

            VStack(spacing: 0) {
                ZStack {
                    Rectangle()
                        .fill(Color.secondary.opacity(0.22))
                        .frame(height: 1)
                    Rectangle()
                        .fill(Color.orange)
                        .frame(width: 3, height: 12)
                }

                Group {
                    if isSingleWord {
                        iosFixedReticleSingleWord(text, orpIndex: orpIdx)
                            .font(.system(size: 36, weight: .semibold, design: .rounded))
                    } else {
                        iosRSVPFormattedText(text, orpIndex: orpIdx)
                            .font(.system(size: 28, weight: .semibold, design: .rounded))
                            .minimumScaleFactor(0.72)
                            .lineLimit(1)
                    }
                }
                .padding(.horizontal, 18)
                .frame(maxWidth: .infinity, minHeight: 96)
                .background(Color(.secondarySystemGroupedBackground))

                ZStack {
                    Rectangle()
                        .fill(Color.secondary.opacity(0.22))
                        .frame(height: 1)
                    Rectangle()
                        .fill(Color.orange)
                        .frame(width: 3, height: 12)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 18))
            .overlay(
                RoundedRectangle(cornerRadius: 18)
                    .strokeBorder(Color.secondary.opacity(0.2), lineWidth: 1)
            )
            .padding(.horizontal, 18)

            if pacerEngine.isPaused {
                Label("Paused · Tap anywhere to resume", systemImage: "pause.circle.fill")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.orange)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Color.orange.opacity(0.14), in: Capsule())
            } else {
                Text(isSingleWord ? "Lock gaze on the orange letter · Tap to pause · Swipe left to rewind" : "Tap to pause · Swipe left to rewind sentence")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)
            }

            Spacer()
        }
    }

    private func iosFixedReticleSingleWord(_ text: String, orpIndex: Int) -> some View {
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

    private func iosRSVPFormattedText(_ text: String, orpIndex: Int) -> Text {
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

    private func iosGuidedParagraphCanvas(_ session: ReadingActiveSession) -> some View {
        let activeChunk = pacerEngine.currentChunk
        let chunksByBlock = Dictionary(grouping: session.chunks, by: \.blockID)

        return ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    ForEach(session.blocks) { block in
                        let blockChunks = chunksByBlock[block.stableKey] ?? []
                        Group {
                            if blockChunks.isEmpty || session.mode == .baselineFreeRead {
                                Text(block.text)
                            } else {
                                Text(buildIOSAttributedBlock(blockChunks: blockChunks, activeChunkID: activeChunk?.id, mode: session.mode))
                            }
                        }
                        .font(block.kind == .heading ? .title3.bold() : .system(size: 18))
                        .lineSpacing(7)
                        .id(block.stableKey)
                    }
                }
                .padding(22)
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

    private func buildIOSAttributedBlock(
        blockChunks: [TextChunk],
        activeChunkID: Int?,
        mode: ReadingMode
    ) -> AttributedString {
        var result = AttributedString()
        for (idx, chunk) in blockChunks.enumerated() {
            var segment = AttributedString(idx == 0 ? chunk.text : " " + chunk.text)
            if let activeID = activeChunkID {
                if chunk.id == activeID {
                    segment.backgroundColor = Color.teal.opacity(0.26)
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

    private func iosTestingView(_ session: ReadingActiveSession) -> some View {
        let letters = ["A", "B", "C", "D", "E"]
        return ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Passage locked — verify comprehension now.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                if !session.passage.questions.isEmpty {
                    ForEach(Array(session.passage.questions.enumerated()), id: \.element.id) { idx, q in
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Q\(idx + 1) of \(session.passage.questions.count) · \(q.kind.label)")
                                .font(.caption.bold())
                                .foregroundStyle(.teal)
                            Text(q.prompt)
                                .font(.headline)
                            ForEach(Array(q.options.enumerated()), id: \.offset) { optIdx, option in
                                let isSelected = session.selectedMCQAnswers[q.id] == optIdx
                                let badge = letters.indices.contains(optIdx) ? letters[optIdx] : "\(optIdx + 1)"
                                Button {
                                    readingState.selectMCQOption(questionId: q.id, optionIndex: optIdx)
                                } label: {
                                    HStack(spacing: 10) {
                                        Text(badge)
                                            .font(.caption.bold())
                                            .frame(width: 24, height: 24)
                                            .background(
                                                isSelected ? Color.teal : Color.secondary.opacity(0.18),
                                                in: Circle()
                                            )
                                            .foregroundStyle(isSelected ? .white : .primary)
                                        Text(option)
                                            .multilineTextAlignment(.leading)
                                        Spacer()
                                    }
                                    .padding(10)
                                    .background(
                                        isSelected ? Color.teal.opacity(0.14) : Color(.tertiarySystemGroupedBackground),
                                        in: RoundedRectangle(cornerRadius: 10)
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(14)
                        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14))
                    }

                    DisclosureGroup(
                        isExpanded: Binding(
                            get: { session.includeOralRecallOnBuiltIn },
                            set: { _ in readingState.toggleBuiltInOralRecall() }
                        )
                    ) {
                        iosOralRecallSection(session)
                            .padding(.top, 10)
                    } label: {
                        Label("Optional: Add 30s WhisperKit Oral Recall", systemImage: "mic.badge.plus")
                            .font(.subheadline.weight(.semibold))
                    }
                    .padding(14)
                    .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14))
                } else {
                    iosOralRecallSection(session)
                }

                Button {
                    readingState.submitTestAndFinish()
                } label: {
                    Text("Score & Finish")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                }
                .buttonStyle(.borderedProminent)
                .tint(.teal)
                .disabled(readingState.isRecording || readingState.isTranscribing)
            }
            .padding(16)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("Comprehension")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func iosOralRecallSection(_ session: ReadingActiveSession) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 8) {
                Text("WhisperKit Oral Summary")
                    .font(.headline)
                Text("Summarize the core thesis and supporting points out loud (up to 45s).")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Button {
                    if readingState.isRecording {
                        readingState.stopOralRecallRecording()
                    } else {
                        readingState.startOralRecallRecording()
                    }
                } label: {
                    Label(
                        readingState.isRecording ? "Stop (\(Int(readingState.recordingElapsed))s)" : "Tap to Record Oral Recall",
                        systemImage: readingState.isRecording ? "stop.circle.fill" : "mic.circle.fill"
                    )
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(readingState.isRecording ? .red : .teal)
                .disabled(readingState.isTranscribing)

                if readingState.isTranscribing {
                    HStack {
                        ProgressView()
                        Text("Transcribing on-device...")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                } else {
                    Text(whisperState.statusText)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }

                TextEditor(
                    text: Binding(
                        get: { readingState.activeSession?.oralTranscript ?? "" },
                        set: { readingState.activeSession?.oralTranscript = $0 }
                    )
                )
                .frame(minHeight: 88)
                .padding(6)
                .background(Color(.tertiarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 8))
            }
            .padding(14)
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12))

            VStack(alignment: .leading, spacing: 10) {
                Text("3-Point Self-Audit")
                    .font(.headline)
                ForEach(SelfAuditCriterion.allCases) { criterion in
                    VStack(alignment: .leading, spacing: 6) {
                        Text(criterion.title)
                            .font(.subheadline.weight(.semibold))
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
                        .pickerStyle(.segmented)
                    }
                }
            }
            .padding(14)
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12))
        }
    }

    private func iosResultsView(_ session: ReadingActiveSession) -> some View {
        let attempt = session.completedAttempt
        let eWPM = Int((attempt?.effectiveWPM ?? 0).rounded())
        let rawWPM = Int((attempt?.rawWPM ?? session.rawWPM).rounded())
        let compPct = Int(((attempt?.comprehensionScore ?? 0) * 100).rounded())

        return ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("EFFECTIVE WPM")
                        .font(.caption.bold())
                        .foregroundStyle(.teal)
                    Text("\(eWPM)")
                        .font(.system(size: 52, weight: .bold, design: .rounded).monospacedDigit())
                        .foregroundStyle(.teal)

                    HStack(spacing: 16) {
                        Label("\(rawWPM) Raw WPM", systemImage: "speedometer")
                        Label("\(compPct)% Recall", systemImage: "checkmark.seal.fill")
                            .foregroundStyle(compPct >= 80 ? .teal : .orange)
                    }
                    .font(.subheadline.weight(.semibold).monospacedDigit())

                    if let adj = session.adaptiveAdjustment {
                        Text(adj.badgeText)
                            .font(.caption.weight(.semibold))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(Color.teal.opacity(0.15), in: Capsule())
                            .foregroundStyle(.teal)
                    }
                }
                .padding(18)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))

                if !session.passage.questions.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Question Breakdown")
                            .font(.headline)
                        ForEach(Array(session.passage.questions.enumerated()), id: \.element.id) { idx, q in
                            let chosen = session.selectedMCQAnswers[q.id]
                            let isCorrect = chosen == q.correctIndex
                            VStack(alignment: .leading, spacing: 5) {
                                HStack(alignment: .top) {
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
                            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12))
                        }
                    }
                }

                if let oral = session.oralEvaluation,
                   (!oral.matchedConcepts.isEmpty || !oral.missedConcepts.isEmpty) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Concept Coverage (tap to inspect)")
                            .font(.headline)
                        ForEach(oral.missedConcepts, id: \.self) { concept in
                            Button {
                                showSourceReview = true
                                readingState.inspectConcept(concept)
                            } label: {
                                Label("Missed: \(concept)", systemImage: "magnifyingglass")
                                    .font(.caption)
                                    .foregroundStyle(.orange)
                            }
                        }
                        ForEach(oral.matchedConcepts, id: \.self) { concept in
                            Button {
                                showSourceReview = true
                                readingState.inspectConcept(concept)
                            } label: {
                                Label("Matched: \(concept)", systemImage: "checkmark.circle")
                                    .font(.caption)
                                    .foregroundStyle(.teal)
                            }
                        }
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12))
                }

                DisclosureGroup("Review Source Passage", isExpanded: $showSourceReview) {
                    ScrollViewReader { proxy in
                        VStack(alignment: .leading, spacing: 10) {
                            ForEach(session.blocks) { block in
                                let isHighlighted = session.inspectedBlockKey == block.stableKey
                                Text(block.text)
                                    .font(block.kind == .heading ? .headline : .body)
                                    .padding(8)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .background(
                                        isHighlighted ? Color.orange.opacity(0.16) : Color.clear,
                                        in: RoundedRectangle(cornerRadius: 8)
                                    )
                                    .id(block.stableKey)
                            }
                        }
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
                .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12))

                Button {
                    closeFlow()
                } label: {
                    Text("Done")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                }
                .buttonStyle(.borderedProminent)
                .tint(.teal)
            }
            .padding(16)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("Results")
        .navigationBarTitleDisplayMode(.inline)
    }
}
