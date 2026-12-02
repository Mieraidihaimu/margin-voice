import Charts
import MarginVoiceCore
import SwiftUI

struct LongitudinalTimelineView: View {
    @ObservedObject var appState: AppState

    private var chartableSessions: [ThinkingSession] {
        appState.filteredTimelineSummaries
            .map(\.session)
            .filter { $0.intensityPre != nil && $0.intensityPost != nil }
            .sorted { $0.createdAt < $1.createdAt }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                headerAndFilters

                if !chartableSessions.isEmpty {
                    emotionalShiftChartCard
                }

                chronologicalSpineSection
            }
            .padding(28)
            .frame(maxWidth: 960, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .background(Color(nsColor: .textBackgroundColor))
    }

    private var headerAndFilters: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Longitudinal Timeline & Shifts")
                .font(.largeTitle.bold())
            Text("Track how articulating worries, emotions, and decisions shifts your clarity over time.")
                .font(.subheadline)
                .foregroundStyle(.secondary)

            HStack(spacing: 10) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        FilterChip(
                            title: "All Categories",
                            isSelected: appState.historyCategoryFilter == nil
                        ) {
                            appState.historyCategoryFilter = nil
                        }

                        ForEach(FrameworkCategory.allCases) { category in
                            FilterChip(
                                title: category.displayName,
                                isSelected: appState.historyCategoryFilter == category
                            ) {
                                appState.historyCategoryFilter = category
                            }
                        }
                    }
                }

                Toggle("High Shift (Δ ≥ 2)", isOn: $appState.historyHighReliefOnly)
                    .toggleStyle(.switch)
                    .controlSize(.small)
                    .fixedSize()
            }
        }
    }

    private var emotionalShiftChartCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Intensity & Clarity Shift (Pre → Post)")
                    .font(.headline)
                Spacer()
                Text("Teal = positive shift · Orange = flat/reversed")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Chart(chartableSessions) { session in
                let pre = session.intensityPre ?? 5
                let post = session.intensityPost ?? 5
                let improved = session.category.checkInStyle.isPositiveShift(pre: pre, post: post)
                let barColor: Color = improved ? .teal : .orange

                RuleMark(
                    x: .value("Session", session.createdAt),
                    yStart: .value("Pre", pre),
                    yEnd: .value("Post", post)
                )
                .lineStyle(StrokeStyle(lineWidth: 4, lineCap: .round))
                .foregroundStyle(barColor.opacity(0.65))

                PointMark(
                    x: .value("Session", session.createdAt),
                    y: .value("Pre", pre)
                )
                .foregroundStyle(.secondary)
                .symbolSize(48)

                PointMark(
                    x: .value("Session", session.createdAt),
                    y: .value("Post", post)
                )
                .foregroundStyle(barColor)
                .symbolSize(70)
            }
            .chartYScale(domain: 1...10)
            .frame(height: 200)
        }
        .padding(16)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 14))
        .overlay(
            RoundedRectangle(cornerRadius: 14)
                .strokeBorder(Color.secondary.opacity(0.15), lineWidth: 1)
        )
    }

    private var chronologicalSpineSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            if appState.filteredTimelineSummaries.isEmpty {
                ContentUnavailableView(
                    "No Matching Sessions",
                    systemImage: "clock.arrow.circlepath",
                    description: Text("Complete a guided framework session to see your chronological timeline here.")
                )
                .frame(maxWidth: .infinity, minHeight: 220)
            } else {
                ForEach(Array(appState.filteredTimelineSummaries.enumerated()), id: \.element.id) { index, summary in
                    let isLast = index == appState.filteredTimelineSummaries.count - 1
                    let accent = categoryAccent(summary.session.category)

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

                        Button {
                            appState.openSession(id: summary.session.id)
                        } label: {
                            VStack(alignment: .leading, spacing: 8) {
                                HStack {
                                    Text(summary.session.frameworkName)
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(accent)
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 2)
                                        .background(accent.opacity(0.14), in: Capsule())

                                    if let pre = summary.session.intensityPre, let post = summary.session.intensityPost {
                                        let improved = summary.session.category.checkInStyle.isPositiveShift(pre: pre, post: post)
                                        Text("\(pre) → \(post)")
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

                                Text("\(summary.takeCount) voice take\(summary.takeCount == 1 ? "" : "s") · \(Int(summary.totalDurationSeconds.rounded()))s spoken")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                            .padding(14)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
                            .overlay(
                                RoundedRectangle(cornerRadius: 12)
                                    .strokeBorder(Color.secondary.opacity(0.15), lineWidth: 1)
                            )
                        }
                        .buttonStyle(.plain)
                        .padding(.bottom, isLast ? 0 : 14)
                    }
                }
            }
        }
    }
}

private struct FilterChip: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.caption.weight(.medium))
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(
                    isSelected ? Color.accentColor.opacity(0.18) : Color.secondary.opacity(0.1),
                    in: Capsule()
                )
                .foregroundStyle(isSelected ? Color.accentColor : .primary)
        }
        .buttonStyle(.plain)
    }
}
