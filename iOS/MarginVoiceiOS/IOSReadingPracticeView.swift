import MarginVoiceUI
import Charts
import MarginVoiceCore
import SwiftUI
import UIKit
import UniformTypeIdentifiers

private enum IOSReadingLevelFilter: String, CaseIterable, Identifiable {
    case all = "All"
    case light = "Light"
    case medium = "Medium"
    case dense = "Dense"

    var id: String { rawValue }

    func matches(_ difficulty: Int) -> Bool {
        switch self {
        case .all: return true
        case .light: return difficulty <= 2
        case .medium: return difficulty == 3
        case .dense: return difficulty >= 4
        }
    }
}

struct IOSReadingPracticeView: View {
    @ObservedObject var readingState: ReadingPracticeState

    @State private var levelFilter: IOSReadingLevelFilter = .all
    @State private var isSettingsPresented: Bool = false
    @State private var isProgressPresented: Bool = false
    @State private var isFileImporterPresented: Bool = false
    @State private var isPasteSheetPresented: Bool = false
    @State private var pasteTitle: String = ""
    @State private var pasteBody: String = ""
    @State private var chapterPickerPassage: ReadingPassage?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                if let status = readingState.statusMessage {
                    statusPill(status)
                }

                compactModeBar

                levelFilterBar

                let passages = displayedPassages
                if passages.isEmpty {
                    ContentUnavailableView(
                        "No Matching Passages",
                        systemImage: "magnifyingglass",
                        description: Text("Try clearing your search or selecting All.")
                    )
                    .padding(.vertical, 28)
                } else {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 280), spacing: 14)], spacing: 12) {
                        ForEach(passages) { passage in
                            passageRowCard(passage)
                        }
                    }
                }
            }
            .padding(.horizontal, 18)
            .padding(.top, 10)
            .padding(.bottom, 32)
            .frame(maxWidth: 960)
            .frame(maxWidth: .infinity)
        }
        .background(MVTheme.paperBackground.ignoresSafeArea())
        .searchable(
            text: $readingState.searchText,
            placement: .navigationBarDrawer(displayMode: .automatic),
            prompt: "Search passages or topics"
        )
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Menu {
                    Button {
                        isPasteSheetPresented = true
                    } label: {
                        Label("Paste Article", systemImage: "doc.on.clipboard")
                    }

                    Button {
                        isFileImporterPresented = true
                    } label: {
                        Label("Import PDF or Markdown", systemImage: "doc.badge.plus")
                    }
                } label: {
                    Image(systemName: "plus")
                        .frame(minWidth: 36, minHeight: 36)
                }
                .accessibilityLabel("Add reading material")

                Button {
                    isProgressPresented = true
                } label: {
                    Image(systemName: "chart.bar")
                        .frame(minWidth: 36, minHeight: 36)
                }
                .accessibilityLabel("Reading progress")
            }
        }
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
        .sheet(isPresented: $isSettingsPresented) {
            IOSReadingSettingsSheet(readingState: readingState)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $isProgressPresented) {
            IOSReadingProgressSheet(readingState: readingState)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $isPasteSheetPresented) {
            iosPasteSheet
        }
        .sheet(item: $chapterPickerPassage) { passage in
            iosChapterSheet(for: passage)
        }
        .alert(
            "Read",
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

    private var displayedPassages: [ReadingPassage] {
        readingState.filteredPassages.filter { levelFilter.matches($0.difficulty) }
    }

    private var compactModeBar: some View {
        Button {
            isSettingsPresented = true
        } label: {
            HStack(spacing: 14) {
                Image(systemName: readingState.selectedMode.systemImage)
                    .font(.title2)
                    .frame(width: 44, height: 44)
                    .background(.white.opacity(0.16), in: Circle())
                VStack(alignment: .leading, spacing: 5) {
                    Text("Reading mode")
                        .font(.caption.weight(.medium))
                    Text(modeSummaryLabel)
                        .font(.headline)
                        .multilineTextAlignment(.leading)
                }
                Spacer(minLength: 0)
                Image(systemName: "slider.horizontal.3")
                    .font(.headline)
                    .accessibilityLabel("Adjust reading mode")
            }
            .foregroundStyle(.white)
            .padding(20)
            .background {
                Landscape.forest
                    .overlay(LinearGradient(colors: [.black.opacity(0.72), .black.opacity(0.35)],
                                            startPoint: .leading, endPoint: .trailing))
            }
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var modeSummaryLabel: String {
        if readingState.selectedMode.usesAdaptiveSpeed {
            return "\(readingState.selectedMode.shortLabel) · \(readingState.targetWPM) wpm"
        }
        return readingState.selectedMode.shortLabel
    }

    private var levelFilterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(IOSReadingLevelFilter.allCases) { level in
                    let isSelected = levelFilter == level
                    Button {
                        withAnimation(.snappy(duration: 0.2)) {
                            levelFilter = level
                        }
                    } label: {
                        Text(level.rawValue).studioFilter(selected: isSelected)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func passageRowCard(_ passage: ReadingPassage) -> some View {
        let chapters = readingState.chapters(for: passage)
        let estMins = max(1, Int((Double(passage.wordCount) / Double(max(120, readingState.targetWPM))).rounded(.up)))

        return Button {
            if chapters.count > 1 {
                chapterPickerPassage = passage
            } else {
                readingState.startDrill(passage: passage, chapterIndex: 0)
            }
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline) {
                    Text(passage.category.uppercased())
                        .font(.caption2.weight(.semibold))
                        .tracking(0.6)
                        .foregroundStyle(Studio.accent)

                    Spacer()

                    Text(chapters.count > 1 ? "~\(estMins) min · \(chapters.count) parts" : "~\(estMins) min")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Text(passage.title)
                    .font(.headline.weight(.medium))
                    .fontDesign(.serif)
                    .foregroundStyle(.primary)
                    .fixedSize(horizontal: false, vertical: true)
                    .multilineTextAlignment(.leading)

                if !passage.expectedConcepts.isEmpty {
                    Text(passage.expectedConcepts.prefix(3).joined(separator: " · "))
                        .font(.subheadline)
                        .foregroundStyle(Studio.secondary)
                        .multilineTextAlignment(.leading)
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .mvEditorialCard(cornerRadius: 14)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .contextMenu {
            if passage.source != .builtIn {
                Button("Delete Passage", role: .destructive) {
                    readingState.deleteImportedPassage(passage)
                }
            }
        }
    }

    private func statusPill(_ text: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(MVTheme.accent)
            Text(text)
                .font(.caption.weight(.medium))
            Spacer()
            Button {
                readingState.statusMessage = nil
            } label: {
                Image(systemName: "xmark")
                    .font(.caption2)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .mvEditorialCard(cornerRadius: 12)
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
                            .foregroundStyle(MVTheme.accent)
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

private struct IOSReadingSettingsSheet: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var readingState: ReadingPracticeState

    var body: some View {
        NavigationStack {
            Form {
                Section("Mode") {
                    ForEach(ReadingMode.allCases) { mode in
                        let selected = readingState.selectedMode == mode
                        Button {
                            readingState.selectedMode = mode
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: mode.systemImage)
                                    .foregroundStyle(selected ? MVTheme.accent : .secondary)
                                    .frame(width: 24)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(mode.shortLabel)
                                        .font(.subheadline.weight(.medium))
                                        .foregroundStyle(.primary)
                                    Text(mode.subtitle)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                if selected {
                                    Image(systemName: "checkmark")
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(MVTheme.accent)
                                }
                            }
                        }
                    }
                }

                if readingState.selectedMode.usesAdaptiveSpeed {
                    Section("Reading Pace") {
                        Stepper(value: $readingState.targetWPM, in: 120...750, step: 15) {
                            HStack {
                                Text("Target Speed")
                                Spacer()
                                Text("\(readingState.targetWPM) wpm")
                                    .monospacedDigit()
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }

                Section("Display") {
                    if readingState.selectedMode.locksSingleWord {
                        LabeledContent("Focus Width", value: "Single word")
                    } else {
                        Picker("Focus Width", selection: $readingState.chunkSize) {
                            ForEach(1...4, id: \.self) { count in
                                Text(count == 1 ? "Word" : "\(count) words").tag(count)
                            }
                        }

                        Picker("Phrasing", selection: $readingState.chunkingStrategy) {
                            ForEach(ChunkingStrategy.allCases) { strategy in
                                Text(strategy.displayName).tag(strategy)
                            }
                        }
                    }

                    Toggle("Pause at punctuation", isOn: $readingState.punctuationPausesEnabled)
                        .tint(MVTheme.accent)
                }
            }
            .navigationTitle("Reading Options")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}

private struct IOSReadingProgressSheet: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var readingState: ReadingPracticeState

    var body: some View {
        let ov = readingState.overview
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    HStack(spacing: 12) {
                        statCard(
                            label: "Best Pace",
                            value: ov.bestEffectiveWPM > 0 ? "\(Int(ov.bestEffectiveWPM.rounded())) wpm" : "—"
                        )
                        statCard(
                            label: "Avg Recall",
                            value: ov.totalDrills > 0 ? "\(Int((ov.averageComprehension * 100).rounded()))%" : "—"
                        )
                        statCard(
                            label: "Sessions",
                            value: "\(ov.totalDrills)"
                        )
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        Text("Effective Pace Over Time")
                            .font(.headline.weight(.medium))
                            .fontDesign(.serif)

                        if ov.trendPoints.isEmpty {
                            ContentUnavailableView(
                                "No Reading History Yet",
                                systemImage: "book",
                                description: Text("Finish a passage to track pace and comprehension.")
                            )
                            .padding(.vertical, 20)
                        } else {
                            Chart {
                                ForEach(ov.trendPoints) { pt in
                                    LineMark(
                                        x: .value("Session", pt.index),
                                        y: .value("Raw", pt.rawWPM),
                                        series: .value("Series", "Raw")
                                    )
                                    .foregroundStyle(Color.secondary.opacity(0.4))
                                    .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [4, 4]))

                                    LineMark(
                                        x: .value("Session", pt.index),
                                        y: .value("Effective", pt.effectiveWPM),
                                        series: .value("Series", "Effective")
                                    )
                                    .foregroundStyle(MVTheme.accent)
                                    .lineStyle(StrokeStyle(lineWidth: 2.5))

                                    PointMark(
                                        x: .value("Session", pt.index),
                                        y: .value("Effective", pt.effectiveWPM)
                                    )
                                    .foregroundStyle(pt.comprehensionScore >= 0.80 ? MVTheme.accent : MVTheme.warmAmber)
                                }
                            }
                            .frame(height: 180)
                        }
                    }
                    .padding(16)
                    .mvEditorialCard(cornerRadius: 14)

                    if !ov.recentAttempts.isEmpty {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Recent Reading")
                                .font(.footnote.weight(.medium))
                                .foregroundStyle(.secondary)

                            ForEach(ov.recentAttempts.prefix(12)) { attempt in
                                let title = readingState.allPassages.first(where: { $0.id == attempt.passageID })?.title ?? attempt.passageID
                                HStack {
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(title)
                                            .font(.subheadline.weight(.medium))
                                            .fontDesign(.serif)
                                            .lineLimit(1)
                                        Text("\(attempt.mode.shortLabel) · \(attempt.createdAt.formatted(date: .abbreviated, time: .shortened))")
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    VStack(alignment: .trailing, spacing: 2) {
                                        Text("\(Int(attempt.effectiveWPM.rounded())) wpm")
                                            .font(.subheadline.monospacedDigit().weight(.medium))
                                            .foregroundStyle(MVTheme.accent)
                                        Text("\(Int((attempt.comprehensionScore * 100).rounded()))% recall")
                                            .font(.caption2.monospacedDigit())
                                            .foregroundStyle(.secondary)
                                    }
                                }
                                .padding(14)
                                .mvEditorialCard(cornerRadius: 12)
                            }
                        }
                    }
                }
                .padding(20)
            }
            .background(MVTheme.paperBackground.ignoresSafeArea())
            .navigationTitle("Reading Progress")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    private func statCard(label: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.headline.monospacedDigit())
                .foregroundStyle(.primary)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .mvEditorialCard(cornerRadius: 12)
    }
}

// MARK: - Full-Screen Active Drill Flow (iOS)

struct IOSReadingDrillFlowView: View {
    @ObservedObject var readingState: ReadingPracticeState
    @ObservedObject var voiceModels: IOSVoiceModels

    @State private var showSourceReview: Bool = false

    var body: some View {
        NavigationStack {
            Group {
                if let session = readingState.activeSession {
                    switch session.stage {
                    case .reading:
                        IOSActiveReaderCanvas(session: session, pacerEngine: readingState.pacerEngine)
                    case .testing:
                        iosTestingView(session)
                    case .results:
                        iosResultsView(session)
                    }
                }
            }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        readingState.closeActiveDrill()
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

    private func iosTestingView(_ session: ReadingActiveSession) -> some View {
        let letters = ["A", "B", "C", "D", "E"]
        return ScrollView {
            LazyVStack(alignment: .leading, spacing: 16) {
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
                        Label("Optional Oral Recall", systemImage: "mic.badge.plus")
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
                Text("Oral Summary")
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
                .disabled(readingState.isTranscribing || (!readingState.isRecording && !voiceModels.canStartRecording))

                if readingState.isRecording {
                    RecordingWaveform(levels: readingState.waveformLevels)
                        .foregroundStyle(.red)
                        .frame(height: 28)
                } else if readingState.isTranscribing {
                    HStack {
                        ProgressView()
                        Text("Transcribing on-device...")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                } else if !voiceModels.hasTranscriptionModel || voiceModels.isDownloading {
                    IOSVoiceModelSetup(voiceModels: voiceModels)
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
                    readingState.closeActiveDrill()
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

private struct IOSActiveReaderCanvas: View {
    let session: ReadingActiveSession
    @ObservedObject var pacerEngine: ReadingPacerEngine
    private let paragraphCanvas: ReadingParagraphCanvas

    init(session: ReadingActiveSession, pacerEngine: ReadingPacerEngine) {
        self.session = session
        self.pacerEngine = pacerEngine
        self.paragraphCanvas = ReadingParagraphCanvas(session: session, pacerEngine: pacerEngine)
    }

    var body: some View {
        VStack(spacing: 0) {
            ProgressView(value: session.mode == .baselineFreeRead ? 0 : pacerEngine.progressFraction)
                .progressViewStyle(.linear)
                .tint(.teal)

            Group {
                if session.mode.usesRSVPStage {
                    iosRSVPCanvas(session)
                } else {
                    paragraphCanvas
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
}
