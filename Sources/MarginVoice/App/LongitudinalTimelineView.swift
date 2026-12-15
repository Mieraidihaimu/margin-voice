import MarginVoiceUI
import AppKit
import Charts
import MarginVoiceCore
import SwiftUI
import UniformTypeIdentifiers

struct LongitudinalTimelineView: View {
    @ObservedObject var appState: AppState
    @State private var inspectedWritingAttempt: WritingAttempt?
    @State private var inspectedReadingEntry: (attempt: ReadingAttempt, title: String)?

    private var chartableSessions: [ThinkingSession] {
        appState.filteredTimelineSummaries
            .map(\.session)
            .filter { $0.intensityPre != nil && $0.intensityPost != nil }
            .sorted { $0.createdAt < $1.createdAt }
    }

    private var entries: [JournalEntry] {
        appState.journalEntries
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                headerAndFilters

                if !entries.isEmpty {
                    insightsStrip
                }

                if (appState.journalFilter == .all || appState.journalFilter == .decompress),
                   !chartableSessions.isEmpty {
                    DisclosureGroup("Check-in trends") {
                        emotionalShiftChartCard.padding(.top, 10)
                    }
                    .font(.headline)
                }

                chronologicalSpineSection
            }
            .padding(28)
            .frame(maxWidth: 960, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .background(Studio.paper)
        .sheet(item: $inspectedWritingAttempt) { attempt in
            MacWritingAttemptDetailSheet(
                attempt: attempt,
                practiceState: appState.writingState,
                onCopyMarkdown: { copyMarkdown(for: attempt) },
                onExportMarkdown: { exportMarkdown(for: attempt) }
            )
        }
        .sheet(
            isPresented: Binding(
                get: { inspectedReadingEntry != nil },
                set: { if !$0 { inspectedReadingEntry = nil } }
            )
        ) {
            if let item = inspectedReadingEntry {
                MacReadingAttemptDetailSheet(attempt: item.attempt, passageTitle: item.title)
            }
        }
    }

    private var headerAndFilters: some View {
        VStack(alignment: .leading, spacing: 12) {
            StudioHeading("Journal", "Revisit reflections, writing drills and reading sessions.")
                .padding(.bottom, 6)

            HStack(spacing: 8) {
                ForEach(JournalEntryFilter.allCases) { filter in
                    FilterChip(
                        title: filter.displayName,
                        isSelected: appState.journalFilter == filter
                    ) {
                        appState.journalFilter = filter
                        if filter == .articulate || filter == .read {
                            appState.historyCategoryFilter = nil
                            appState.historyHighReliefOnly = false
                        }
                    }
                }
            }

            if appState.journalFilter == .all || appState.journalFilter == .decompress {
                HStack(spacing: 10) {
                    Picker("Reflection topic", selection: $appState.historyCategoryFilter) {
                        Text("All topics").tag(nil as FrameworkCategory?)
                        ForEach(FrameworkCategory.allCases) { category in
                            Text(category.displayName).tag(Optional(category))
                        }
                    }
                    .fixedSize()
                    Spacer()

                    Toggle("High Shift (Δ ≥ 2)", isOn: $appState.historyHighReliefOnly)
                        .toggleStyle(.switch)
                        .controlSize(.small)
                        .fixedSize()
                }
            }
        }
    }

    private var insightsStrip: some View {
        let summary = appState.journalInsights
        return HStack(spacing: 12) {
            insightStatCard(
                label: "Decompress",
                value: "\(summary.decompressCount)",
                subtitle: summary.checkedInCount > 0
                    ? "\(summary.positiveShiftCount)/\(summary.checkedInCount) calmer or clearer"
                    : "Reflections"
            )
            insightStatCard(
                label: "Articulate",
                value: "\(summary.articulateCount)",
                subtitle: summary.articulateCount > 0 ? "Avg rubric \(summary.averageRubricPercent)%" : "Framework drills"
            )
            insightStatCard(
                label: "Read",
                value: "\(summary.readCount)",
                subtitle: summary.bestEffectiveWPM > 0 ? "Best \(summary.bestEffectiveWPM) eWPM" : "Comprehension checks"
            )
        }
    }

    private func insightStatCard(label: String, value: String, subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label.uppercased())
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.secondary)
            Text(value)
                .font(.title2.bold().monospacedDigit())
            Text(subtitle)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(Studio.surface, in: RoundedRectangle(cornerRadius: 12))
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(Color.secondary.opacity(0.15), lineWidth: 1)
        )
    }

    private var emotionalShiftChartCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Before & After Check-Ins")
                    .font(.headline)
                Spacer()
                Text("Teal = positive shift · Orange = flat/reversed")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            if chartableSessions.contains(where: { $0.category == .specificEmotions }) {
                Text("Specific Emotions sessions track emotional clarity.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Chart(chartableSessions) { session in
                let pre = session.intensityPre ?? 5
                let post = session.intensityPost ?? 5
                let style = session.category.checkInStyle
                let improved = style.isPositiveShift(pre: pre, post: post)
                let barColor: Color = improved ? .teal : .orange

                RuleMark(
                    x: .value("Session", session.createdAt),
                    yStart: .value("\(style.metricName) before", pre),
                    yEnd: .value("\(style.metricName) after", post)
                )
                .lineStyle(StrokeStyle(lineWidth: 4, lineCap: .round))
                .foregroundStyle(barColor.opacity(0.65))

                PointMark(
                    x: .value("Session", session.createdAt),
                    y: .value("\(style.metricName) before", pre)
                )
                .foregroundStyle(.secondary)
                .symbolSize(48)

                PointMark(
                    x: .value("Session", session.createdAt),
                    y: .value("\(style.metricName) after", post)
                )
                .foregroundStyle(barColor)
                .symbolSize(70)
            }
            .chartXScale(range: .plotDimension(padding: 22))
            .chartYScale(domain: 1...10)
            .frame(height: 200)
        }
        .padding(16)
        .background(Studio.surface, in: RoundedRectangle(cornerRadius: 14))
        .overlay(
            RoundedRectangle(cornerRadius: 14)
                .strokeBorder(Color.secondary.opacity(0.15), lineWidth: 1)
        )
    }

    private var chronologicalSpineSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            if entries.isEmpty {
                ContentUnavailableView(
                    "No Matching Entries",
                    systemImage: "text.book.closed",
                    description: Text("Complete a Decompress session, Articulate drill, or Read check to see your unified journal here.")
                )
                .frame(maxWidth: .infinity, minHeight: 220)
            } else {
                ForEach(Array(entries.enumerated()), id: \.element.id) { index, entry in
                    let isLast = index == entries.count - 1
                    let accent = accentColor(for: entry)

                    HStack(alignment: .top, spacing: 14) {
                        VStack(spacing: 0) {
                            Circle()
                                .fill(accent)
                                .frame(width: 12, height: 12)
                                .padding(.top, 6)
                            if !isLast {
                                Rectangle()
                                    .fill(Color.secondary.opacity(0.22))
                                    .frame(width: 2)
                                    .frame(maxHeight: .infinity)
                                    .padding(.vertical, 4)
                            }
                        }
                        .frame(width: 16)

                        journalEntryCard(entry, accent: accent)
                            .padding(.bottom, isLast ? 0 : 14)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func journalEntryCard(_ entry: JournalEntry, accent: Color) -> some View {
        switch entry.kind {
        case .decompress(let summary):
            Button {
                appState.openSession(id: summary.session.id)
            } label: {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("Decompress · \(summary.session.frameworkName)")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(accent)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 2)
                            .background(accent.opacity(0.14), in: Capsule())

                        if let pre = summary.session.intensityPre, let post = summary.session.intensityPost {
                            let style = summary.session.category.checkInStyle
                            let improved = style.isPositiveShift(pre: pre, post: post)
                            Text("\(style.metricName) · \(pre) → \(post)")
                                .font(.caption.monospacedDigit().weight(.bold))
                                .foregroundStyle(improved ? .teal : .orange)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2)
                                .background(
                                    (improved ? Color.teal : Color.orange).opacity(0.14),
                                    in: Capsule()
                                )
                        }

                        Spacer()

                        Text(summary.session.createdAt, style: .date)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    Text(summary.session.title)
                        .font(.headline)
                        .foregroundStyle(.primary)

                    if let preview = summary.takeawayPreview {
                        Text(preview)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                    }

                    Text("\(summary.takeCount) note\(summary.takeCount == 1 ? "" : "s")")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Studio.surface, in: RoundedRectangle(cornerRadius: 12))
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .strokeBorder(Color.secondary.opacity(0.15), lineWidth: 1)
                )
            }
            .buttonStyle(.plain)
            .contextMenu {
                Button("Delete Entry", role: .destructive) {
                    appState.deleteSession(id: summary.session.id)
                }
            }

        case .articulate(let attempt, let bite, let drill):
            let scorePct = Int((attempt.rubricScore * 100).rounded())
            Button {
                inspectedWritingAttempt = attempt
            } label: {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("Articulate · \(bite?.title ?? attempt.biteId)")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(accent)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 2)
                            .background(accent.opacity(0.14), in: Capsule())

                        Text("\(scorePct)% rubric")
                            .font(.caption.monospacedDigit().weight(.bold))
                            .foregroundStyle(scorePct >= 75 ? .teal : .orange)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2)
                            .background(
                                (scorePct >= 75 ? Color.teal : Color.orange).opacity(0.14),
                                in: Capsule()
                            )

                        Spacer()

                        Text(attempt.createdAt, style: .date)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    Text(drill?.title ?? bite?.pillar.displayName ?? "Framework Drill")
                        .font(.headline)
                        .foregroundStyle(.primary)

                    if !attempt.transcript.isEmpty {
                        Text(attempt.transcript)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                    }

                    Text("\(attempt.inputMode.displayName) · \(attempt.confidence.title)")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Studio.surface, in: RoundedRectangle(cornerRadius: 12))
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .strokeBorder(Color.secondary.opacity(0.15), lineWidth: 1)
                )
            }
            .buttonStyle(.plain)
            .contextMenu {
                Button("Copy Markdown") {
                    copyMarkdown(for: attempt)
                }
                Button("Delete Entry", role: .destructive) {
                    appState.writingState.deleteAttempt(attempt)
                }
            }

        case .read(let attempt, let passageTitle):
            let compPct = Int((attempt.comprehensionScore * 100).rounded())
            let eWPM = Int(attempt.effectiveWPM.rounded())
            Button {
                inspectedReadingEntry = (attempt, passageTitle)
            } label: {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("Read · \(attempt.mode.shortLabel)")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(accent)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 2)
                            .background(accent.opacity(0.14), in: Capsule())

                        Text("\(eWPM) eWPM · \(compPct)%")
                            .font(.caption.monospacedDigit().weight(.bold))
                            .foregroundStyle(.secondary)

                        Spacer()

                        Text(attempt.createdAt, style: .date)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    Text(passageTitle)
                        .font(.headline)
                        .foregroundStyle(.primary)

                    if let transcript = attempt.oralTranscript, !transcript.isEmpty {
                        Text(transcript)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                    }
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Studio.surface, in: RoundedRectangle(cornerRadius: 12))
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .strokeBorder(Color.secondary.opacity(0.15), lineWidth: 1)
                )
            }
            .buttonStyle(.plain)
            .contextMenu {
                Button("Delete Entry", role: .destructive) {
                    appState.readingState.deleteAttempt(attempt)
                }
            }
        }
    }

    private func accentColor(for entry: JournalEntry) -> Color {
        switch entry.kind {
        case .decompress(let summary):
            return categoryAccent(summary.session.category)
        case .articulate:
            return .teal
        case .read:
            return .orange
        }
    }

    private func copyMarkdown(for attempt: WritingAttempt) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(appState.writingState.markdown(for: attempt), forType: .string)
    }

    private func exportMarkdown(for attempt: WritingAttempt) {
        let bite = WritingCatalog.bite(withId: attempt.biteId)
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.plainText]
        panel.nameFieldStringValue = WritingMarkdownExporter.suggestedFilename(for: attempt, bite: bite)
        if panel.runModal() == .OK, let url = panel.url {
            try? appState.writingState.markdown(for: attempt).write(to: url, atomically: true, encoding: .utf8)
        }
    }
}

private struct MacReadingAttemptDetailSheet: View {
    @Environment(\.dismiss) private var dismiss
    let attempt: ReadingAttempt
    let passageTitle: String

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(passageTitle)
                        .font(.title2.bold())
                    Text("\(attempt.mode.displayName) · \(Int(attempt.readingDurationSec.rounded()))s · \(attempt.createdAt.formatted(date: .abbreviated, time: .shortened))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button("Done") { dismiss() }
                    .keyboardShortcut(.cancelAction)
            }

            HStack(spacing: 12) {
                statBox(label: "Effective WPM", value: "\(Int(attempt.effectiveWPM.rounded()))")
                statBox(label: "Raw WPM", value: "\(Int(attempt.rawWPM.rounded()))")
                statBox(label: "Comprehension", value: "\(Int((attempt.comprehensionScore * 100).rounded()))%")
            }

            if let transcript = attempt.oralTranscript, !transcript.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text("RECALL SUMMARY")
                        .font(.caption2.bold())
                        .foregroundStyle(.secondary)
                    ScrollView {
                        Text(transcript)
                            .font(.body)
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .padding(12)
                .background(Color.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
            }

            Spacer()
        }
        .padding(22)
        .frame(width: 500, height: 340)
    }

    private func statBox(label: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.headline.monospacedDigit())
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(Color.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 8))
    }
}

private struct FilterChip: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title).studioFilter(selected: isSelected)
        }
        .buttonStyle(.plain)
    }
}
