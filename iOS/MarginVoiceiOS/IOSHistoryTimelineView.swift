import MarginVoiceUI
import Charts
import MarginVoiceCore
import SwiftUI
import UniformTypeIdentifiers

struct IOSHistoryTimelineView: View {
    @ObservedObject var appState: IOSAppState
    @State private var isInsightsPresented = false
    @State private var inspectedWritingAttempt: WritingAttempt?
    @State private var inspectedReadingEntry: (attempt: ReadingAttempt, title: String)?
    @State private var journalExport: JournalMarkdownDocument?
    @State private var journalExportFilename = ""
    @State private var isJournalExportPresented = false

    private var chartableSessions: [ThinkingSession] {
        appState.filteredTimelineSummaries
            .map(\.session)
            .filter { $0.intensityPre != nil && $0.intensityPost != nil }
            .sorted { $0.createdAt < $1.createdAt }
    }

    private var entries: [JournalEntry] {
        appState.journalEntries
    }

    private var groupedEntries: [JournalMonthGroup] {
        JournalFeed.groupByMonth(entries)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                if !appState.timelineSummaries.isEmpty || !appState.writingState.overview.recentAttempts.isEmpty
                    || !appState.readingState.overview.recentAttempts.isEmpty {
                    insightsButton
                }

                pillarFilterBar

                if appState.historyCategoryFilter != nil || appState.historyHighReliefOnly {
                    Button {
                        appState.historyCategoryFilter = nil
                        appState.historyHighReliefOnly = false
                    } label: {
                        let topic = appState.historyCategoryFilter?.displayName ?? "All topics"
                        Label(appState.historyHighReliefOnly ? "\(topic) · High shift" : topic, systemImage: "xmark.circle.fill")
                            .font(.subheadline)
                    }
                    .accessibilityHint("Clear reflection filters")
                }

                if entries.isEmpty {
                    let filtered = appState.journalFilter != .all || appState.historyCategoryFilter != nil || appState.historyHighReliefOnly
                    ContentUnavailableView {
                        Label(filtered ? "No matching entries" : "Your journal is empty", systemImage: "text.book.closed")
                    } description: {
                        Text(filtered ? "Try another topic or activity." : "Your reflections, writing drills and reading sessions will appear here.")
                    } actions: {
                        if filtered {
                            Button("Clear filters") {
                                appState.journalFilter = .all
                                appState.historyCategoryFilter = nil
                                appState.historyHighReliefOnly = false
                            }
                        }
                    }
                    .padding(.top, 40)
                } else {
                    VStack(alignment: .leading, spacing: 24) {
                        ForEach(groupedEntries) { group in
                            VStack(alignment: .leading, spacing: 10) {
                                Text(group.monthTitle)
                                    .font(.caption.weight(.semibold))
                                    .tracking(0.8)
                                    .foregroundStyle(.secondary)

                                VStack(spacing: 12) {
                                    ForEach(group.entries) { entry in
                                        journalCard(for: entry)
                                    }
                                }
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, 18)
            .padding(.top, 10)
            .padding(.bottom, 32)
            .frame(maxWidth: 800)
            .frame(maxWidth: .infinity)
        }
        .background(MVTheme.paperBackground.ignoresSafeArea())
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button(action: exportJournal) {
                    Label("Export Journal & Progress", systemImage: "square.and.arrow.up")
                }
            }
            if appState.journalFilter == .all || appState.journalFilter == .decompress {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Picker("Reflection topic", selection: $appState.historyCategoryFilter) {
                            Text("All topics").tag(nil as FrameworkCategory?)
                            ForEach(FrameworkCategory.allCases) { category in
                                Text(category.displayName).tag(Optional(category))
                            }
                        }
                        .pickerStyle(.inline)
                        Divider()
                        Toggle("High shift only", isOn: $appState.historyHighReliefOnly)
                    } label: {
                        Image(systemName: "slider.horizontal.3")
                    }
                    .accessibilityLabel("Filter reflections")
                }
            }
        }
        .fileExporter(
            isPresented: $isJournalExportPresented,
            document: journalExport,
            contentTypes: JournalMarkdownDocument.readableContentTypes,
            defaultFilename: journalExportFilename
        ) { result in
            journalExport = nil
            if case .failure(let error) = result {
                appState.errorMessage = "Could not export the journal. \(error.localizedDescription)"
            }
        } onCancellation: {
            journalExport = nil
        }
        .sheet(isPresented: $isInsightsPresented) {
            IOSJournalInsightsSheet(
                summary: appState.journalInsights,
                sessions: chartableSessions
            )
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
        }
        .sheet(item: $inspectedWritingAttempt) { attempt in
            IOSWritingAttemptSheet(attempt: attempt, practiceState: appState.writingState)
        }
        .sheet(
            isPresented: Binding(
                get: { inspectedReadingEntry != nil },
                set: { if !$0 { inspectedReadingEntry = nil } }
            )
        ) {
            if let item = inspectedReadingEntry {
                IOSReadingAttemptSheet(attempt: item.attempt, passageTitle: item.title)
            }
        }
    }

    private func exportJournal() {
        let exportedAt = Date()
        do {
            let markdown = try JournalMarkdownExporter.export(databaseManager: appState.databaseManager, exportedAt: exportedAt)
            journalExport = JournalMarkdownDocument(data: Data(markdown.utf8))
            journalExportFilename = JournalMarkdownExporter.suggestedFilename(exportedAt: exportedAt)
            isJournalExportPresented = true
        } catch {
            appState.errorMessage = "Could not export the journal. \(error.localizedDescription)"
        }
    }

    @ViewBuilder
    private func journalCard(for entry: JournalEntry) -> some View {
        switch entry.kind {
        case .decompress(let summary):
            decompressEntryCard(summary)
        case .articulate(let attempt, let bite, let drill):
            articulateEntryCard(attempt, bite: bite, drill: drill)
        case .read(let attempt, let passageTitle):
            readEntryCard(attempt, passageTitle: passageTitle)
        }
    }

    private func decompressEntryCard(_ summary: SessionTimelineSummary) -> some View {
        let dotColor = iosCategoryAccent(summary.session.category)
        return Button {
            appState.openSession(id: summary.session.id)
        } label: {
            VStack(alignment: .leading, spacing: 7) {
                HStack(spacing: 6) {
                    Image(systemName: "wind").foregroundStyle(dotColor).accessibilityLabel("Decompress")

                    Text(summary.session.frameworkName)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(Studio.secondary)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)

                    Spacer(minLength: 8)

                    Text(summary.session.createdAt.formatted(.dateTime.day().month(.abbreviated)))
                        .font(.caption)
                        .foregroundStyle(Studio.secondary)
                }

                Text(summary.session.title)
                    .font(.headline.weight(.medium))
                    .fontDesign(.serif)
                    .foregroundStyle(.primary)
                    .multilineTextAlignment(.leading)

                if let pre = summary.session.intensityPre, let post = summary.session.intensityPost {
                    Text("\(summary.session.category.checkInStyle.metricName) · \(pre) → \(post)")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                }

                if let preview = summary.takeawayPreview {
                    Text(preview)
                        .font(.subheadline)
                        .foregroundStyle(Studio.secondary)
                        .lineSpacing(2)
                        .lineLimit(2)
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
            Button("Delete Entry", role: .destructive) {
                appState.deleteSession(id: summary.session.id)
            }
        }
    }

    private func articulateEntryCard(
        _ attempt: WritingAttempt,
        bite: WritingBite?,
        drill: WritingDrill?
    ) -> some View {
        let scorePct = Int((attempt.rubricScore * 100).rounded())
        return Button {
            inspectedWritingAttempt = attempt
        } label: {
            VStack(alignment: .leading, spacing: 7) {
                HStack(spacing: 6) {
                    Image(systemName: "text.alignleft").foregroundStyle(MVTheme.accent).accessibilityLabel("Articulate")

                    Text(bite?.title ?? attempt.biteId)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(Studio.secondary)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)

                    Text("· \(scorePct)%")
                        .font(.caption.monospacedDigit().weight(.semibold))
                        .foregroundStyle(scorePct >= 75 ? MVTheme.accent : MVTheme.warmAmber)

                    Spacer(minLength: 8)

                    Text(attempt.createdAt.formatted(.dateTime.day().month(.abbreviated)))
                        .font(.caption)
                        .foregroundStyle(Studio.secondary)
                }

                Text(drill?.title ?? bite?.pillar.displayName ?? "Framework Drill")
                    .font(.headline.weight(.medium))
                    .fontDesign(.serif)
                    .foregroundStyle(.primary)
                    .multilineTextAlignment(.leading)

                if !attempt.transcript.isEmpty {
                    Text(attempt.transcript)
                        .font(.subheadline)
                        .foregroundStyle(Studio.secondary)
                        .lineSpacing(2)
                        .lineLimit(2)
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
            Button("Delete Entry", role: .destructive) {
                appState.writingState.deleteAttempt(attempt)
            }
        }
    }

    private func readEntryCard(_ attempt: ReadingAttempt, passageTitle: String) -> some View {
        let compPct = Int((attempt.comprehensionScore * 100).rounded())
        let eWPM = Int(attempt.effectiveWPM.rounded())
        return Button {
            inspectedReadingEntry = (attempt, passageTitle)
        } label: {
            VStack(alignment: .leading, spacing: 7) {
                HStack(spacing: 6) {
                    Image(systemName: "book").foregroundStyle(MVTheme.warmAmber).accessibilityLabel("Read")

                    Text("Read · \(attempt.mode.shortLabel)")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(Studio.secondary)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)

                    Text("· \(eWPM) eWPM · \(compPct)%")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)

                    Spacer(minLength: 8)

                    Text(attempt.createdAt.formatted(.dateTime.day().month(.abbreviated)))
                        .font(.caption)
                        .foregroundStyle(Studio.secondary)
                }

                Text(passageTitle)
                    .font(.headline.weight(.medium))
                    .fontDesign(.serif)
                    .foregroundStyle(.primary)
                    .multilineTextAlignment(.leading)

                if let transcript = attempt.oralTranscript, !transcript.isEmpty {
                    Text(transcript)
                        .font(.subheadline)
                        .foregroundStyle(Studio.secondary)
                        .lineSpacing(2)
                        .lineLimit(2)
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
            Button("Delete Entry", role: .destructive) {
                appState.readingState.deleteAttempt(attempt)
            }
        }
    }

    private var pillarFilterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(JournalEntryFilter.allCases) { filter in
                    tabFilter(filter.displayName, selected: appState.journalFilter == filter) {
                        appState.journalFilter = filter
                        if filter == .articulate || filter == .read {
                            appState.historyCategoryFilter = nil
                            appState.historyHighReliefOnly = false
                        }
                    }
                }
            }
        }
    }

    private func activityCounts(_ summary: JournalInsightsSummary) -> String {
        [(summary.decompressCount, "reflection"), (summary.articulateCount, "drill"), (summary.readCount, "read")]
            .map { count, noun in "\(count) \(noun)\(count == 1 ? "" : "s")" }
            .joined(separator: " · ")
    }

    private var insightsButton: some View {
        let summary = appState.journalInsights
        return Button {
            isInsightsPresented = true
        } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 6) {
                    Label("Journal insights", systemImage: "chart.bar")
                        .font(.headline)
                    Text(activityCounts(summary))
                        .font(.subheadline)
                        .multilineTextAlignment(.leading)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.subheadline.bold())
            }
            .foregroundStyle(.white)
            .padding(20)
            .background {
                Landscape.night
                    .overlay(LinearGradient(colors: [.black.opacity(0.65), .black.opacity(0.25)],
                                            startPoint: .leading, endPoint: .trailing))
            }
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private func tabFilter(_ title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).studioFilter(selected: selected)
        }
        .buttonStyle(.plain)
    }
}

private struct JournalMarkdownDocument: FileDocument {
    static let readableContentTypes = [UTType(filenameExtension: "md", conformingTo: .plainText) ?? .plainText]

    let data: Data

    init(data: Data) {
        self.data = data
    }

    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents else {
            throw CocoaError(.fileReadCorruptFile)
        }
        self.data = data
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

private struct IOSReadingAttemptSheet: View {
    @Environment(\.dismiss) private var dismiss
    let attempt: ReadingAttempt
    let passageTitle: String

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(spacing: 12) {
                        statCard(label: "Effective WPM", value: "\(Int(attempt.effectiveWPM.rounded()))")
                        statCard(label: "Raw WPM", value: "\(Int(attempt.rawWPM.rounded()))")
                        statCard(label: "Comprehension", value: "\(Int((attempt.comprehensionScore * 100).rounded()))%")
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        Text("SESSION DETAILS")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.secondary)
                        Text("\(attempt.mode.displayName) · \(Int(attempt.readingDurationSec.rounded()))s · \(attempt.createdAt.formatted(date: .abbreviated, time: .shortened))")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }

                    if let transcript = attempt.oralTranscript, !transcript.isEmpty {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("RECALL SUMMARY")
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(.secondary)
                            Text(transcript)
                                .font(.body)
                                .textSelection(.enabled)
                        }
                        .padding(14)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .mvEditorialCard(cornerRadius: 12)
                    }
                }
                .padding(20)
            }
            .background(MVTheme.paperBackground.ignoresSafeArea())
            .navigationTitle(passageTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    private func statCard(label: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.headline.monospacedDigit())
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .mvEditorialCard(cornerRadius: 12)
    }
}

private struct IOSJournalInsightsSheet: View {
    @Environment(\.dismiss) private var dismiss
    let summary: JournalInsightsSummary
    let sessions: [ThinkingSession]

    private var summarySentence: String {
        if summary.checkedInCount == 0 {
            return "Complete sessions with before-and-after check-ins to track how frameworks shift your state."
        }
        return "\(summary.positiveShiftCount) of \(summary.checkedInCount) checked-in decompression sessions ended calmer or clearer."
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    HStack(spacing: 12) {
                        insightTile(label: "Decompress", value: "\(summary.decompressCount)")
                        insightTile(
                            label: "Articulate",
                            value: summary.articulateCount > 0 ? "\(summary.articulateCount) · \(summary.averageRubricPercent)%" : "0"
                        )
                        insightTile(
                            label: "Read Best",
                            value: summary.bestEffectiveWPM > 0 ? "\(summary.bestEffectiveWPM) eWPM" : "—"
                        )
                    }

                    Text(summarySentence)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)

                    if sessions.count >= 2 {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("Before & After Check-Ins")
                                .font(.headline.weight(.medium))
                                .fontDesign(.serif)

                            if sessions.contains(where: { $0.category == .specificEmotions }) {
                                Text("Specific Emotions sessions track emotional clarity.")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }

                            Chart(sessions) { session in
                                let pre = session.intensityPre ?? 5
                                let post = session.intensityPost ?? 5
                                let style = session.category.checkInStyle
                                let improved = style.isPositiveShift(pre: pre, post: post)
                                let color: Color = improved ? MVTheme.accent : MVTheme.warmAmber

                                RuleMark(
                                    x: .value("Session", session.createdAt),
                                    yStart: .value("\(style.metricName) before", pre),
                                    yEnd: .value("\(style.metricName) after", post)
                                )
                                .lineStyle(StrokeStyle(lineWidth: 4, lineCap: .round))
                                .foregroundStyle(color.opacity(0.65))

                                PointMark(
                                    x: .value("Session", session.createdAt),
                                    y: .value("\(style.metricName) before", pre)
                                )
                                .foregroundStyle(.secondary)

                                PointMark(
                                    x: .value("Session", session.createdAt),
                                    y: .value("\(style.metricName) after", post)
                                )
                                .foregroundStyle(color)
                            }
                            .chartYScale(domain: 1...10)
                            .frame(height: 200)
                        }
                        .padding(16)
                        .mvEditorialCard(cornerRadius: 16)
                    } else {
                        ContentUnavailableView(
                            "Not Enough Check-Ins Yet",
                            systemImage: "chart.line.uptrend.xyaxis",
                            description: Text("Log at least two sessions with before-and-after check-ins to view your trend.")
                        )
                        .padding(.top, 24)
                    }
                }
                .padding(20)
            }
            .background(MVTheme.paperBackground.ignoresSafeArea())
            .navigationTitle("Insights")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    private func insightTile(label: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.subheadline.weight(.semibold).monospacedDigit())
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .mvEditorialCard(cornerRadius: 12)
    }
}
