import Charts
import MarginVoiceCore
import SwiftUI

struct IOSHistoryTimelineView: View {
    @ObservedObject var appState: IOSAppState

    private var chartableSessions: [ThinkingSession] {
        appState.filteredTimelineSummaries
            .map(\.session)
            .filter { $0.intensityPre != nil && $0.intensityPost != nil }
            .sorted { $0.createdAt < $1.createdAt }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                filterBar

                if !chartableSessions.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Intensity & Clarity Shift (Pre → Post)")
                            .font(.headline)

                        Chart(chartableSessions) { session in
                            let pre = session.intensityPre ?? 5
                            let post = session.intensityPost ?? 5
                            let color: Color = session.category.checkInStyle.isPositiveShift(pre: pre, post: post) ? .teal : .orange

                            RuleMark(
                                x: .value("Session", session.createdAt),
                                yStart: .value("Pre", pre),
                                yEnd: .value("Post", post)
                            )
                            .lineStyle(StrokeStyle(lineWidth: 4, lineCap: .round))
                            .foregroundStyle(color.opacity(0.65))

                            PointMark(
                                x: .value("Session", session.createdAt),
                                y: .value("Pre", pre)
                            )
                            .foregroundStyle(.secondary)

                            PointMark(
                                x: .value("Session", session.createdAt),
                                y: .value("Post", post)
                            )
                            .foregroundStyle(color)
                        }
                        .chartYScale(domain: 1...10)
                        .frame(height: 170)
                    }
                    .padding(14)
                    .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 14))
                }

                if appState.filteredTimelineSummaries.isEmpty {
                    ContentUnavailableView(
                        "No Sessions Yet",
                        systemImage: "clock.arrow.circlepath",
                        description: Text("Your completed and in-progress sessions will appear along this timeline.")
                    )
                    .padding(.top, 32)
                } else {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(Array(appState.filteredTimelineSummaries.enumerated()), id: \.element.id) { index, summary in
                            let isLast = index == appState.filteredTimelineSummaries.count - 1
                            let accent = iosCategoryAccent(summary.session.category)

                            HStack(alignment: .top, spacing: 12) {
                                VStack(spacing: 0) {
                                    Circle()
                                        .fill(accent)
                                        .frame(width: 10, height: 10)
                                        .padding(.top, 6)
                                    if !isLast {
                                        Rectangle()
                                            .fill(Color.secondary.opacity(0.22))
                                            .frame(width: 2)
                                            .frame(maxHeight: .infinity)
                                            .padding(.vertical, 4)
                                    }
                                }
                                .frame(width: 14)

                                Button {
                                    appState.openSession(id: summary.session.id)
                                } label: {
                                    VStack(alignment: .leading, spacing: 6) {
                                        HStack {
                                            Text(summary.session.frameworkName)
                                                .font(.caption2.weight(.bold))
                                                .foregroundStyle(accent)
                                                .padding(.horizontal, 7)
                                                .padding(.vertical, 2)
                                                .background(accent.opacity(0.14), in: Capsule())

                                            if let pre = summary.session.intensityPre, let post = summary.session.intensityPost {
                                                let improved = summary.session.category.checkInStyle.isPositiveShift(pre: pre, post: post)
                                                Text("\(pre)→\(post)")
                                                    .font(.caption2.monospacedDigit().bold())
                                                    .foregroundStyle(improved ? .teal : .orange)
                                            }

                                            Spacer()

                                            Text(summary.session.createdAt, style: .date)
                                                .font(.caption2)
                                                .foregroundStyle(.secondary)
                                        }

                                        Text(summary.session.title)
                                            .font(.subheadline.weight(.semibold))
                                            .foregroundStyle(.primary)

                                        if let preview = summary.takeawayPreview {
                                            Text(preview)
                                                .font(.caption)
                                                .foregroundStyle(.secondary)
                                                .lineLimit(2)
                                        }
                                    }
                                    .padding(12)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 12))
                                }
                                .buttonStyle(.plain)
                                .contextMenu {
                                    Button("Delete Session", role: .destructive) {
                                        appState.deleteSession(id: summary.session.id)
                                    }
                                }
                                .padding(.bottom, isLast ? 0 : 12)
                            }
                        }
                    }
                }
            }
            .padding(16)
        }
    }

    private var filterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                chip("All", selected: appState.historyCategoryFilter == nil) {
                    appState.historyCategoryFilter = nil
                }
                ForEach(FrameworkCategory.allCases) { category in
                    chip(category.displayName, selected: appState.historyCategoryFilter == category) {
                        appState.historyCategoryFilter = category
                    }
                }
                chip("Shift Δ≥2", selected: appState.historyHighReliefOnly) {
                    appState.historyHighReliefOnly.toggle()
                }
            }
        }
    }

    private func chip(_ title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.caption.weight(.medium))
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(
                    selected ? Color.accentColor.opacity(0.18) : Color(.secondarySystemBackground),
                    in: Capsule()
                )
                .foregroundStyle(selected ? Color.accentColor : .primary)
        }
        .buttonStyle(.plain)
    }
}
