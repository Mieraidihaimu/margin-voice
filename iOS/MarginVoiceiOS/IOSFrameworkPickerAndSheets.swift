import MarginVoiceCore
import SwiftUI

struct IOSFrameworkPickerView: View {
    @ObservedObject var appState: IOSAppState

    private var isDefaultBrowseMode: Bool {
        appState.frameworkFilter == .all
            && appState.frameworkSearchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                if let candidate = appState.resumeCandidate,
                   appState.frameworkSearchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    resumeBanner(candidate)
                }

                if isDefaultBrowseMode && !appState.quickAccessFrameworks.isEmpty {
                    quickStartRail
                }

                filterPillsBar

                if appState.filteredFrameworks.isEmpty {
                    emptyStateView
                } else if isDefaultBrowseMode {
                    groupedFrameworkSections
                } else {
                    flatFilteredList
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
        .searchable(
            text: $appState.frameworkSearchText,
            placement: .navigationBarDrawer(displayMode: .automatic),
            prompt: "Search frameworks or how you feel..."
        )
        .sheet(item: $appState.previewedFramework) { framework in
            IOSFrameworkPreviewSheet(
                framework: framework,
                isPinned: appState.isPinned(framework.id),
                stats: appState.frameworkUsageStats[framework.id],
                onTogglePin: { appState.togglePin(frameworkId: framework.id) },
                onStart: {
                    appState.previewedFramework = nil
                    appState.startSession(framework: framework)
                }
            )
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
        }
    }

    private func resumeBanner(_ candidate: ResumeSessionCandidate) -> some View {
        let accent = iosCategoryAccent(candidate.framework.category)
        return VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .center, spacing: 8) {
                Image(systemName: candidate.framework.iconName)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(accent)

                VStack(alignment: .leading, spacing: 2) {
                    Text("Continue \(candidate.framework.name)")
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(1)
                    Text("Step \(candidate.currentStepNumber) of \(candidate.totalSteps) · \(candidate.session.title)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                Spacer(minLength: 4)

                Button("Resume") {
                    appState.openSession(id: candidate.session.id, in: .frameworks)
                }
                .buttonStyle(.borderedProminent)
                .tint(accent)
                .controlSize(.small)

                Button {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        appState.dismissResumeCandidate()
                    }
                } label: {
                    Image(systemName: "xmark")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .frame(width: 28, height: 28)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Dismiss resume banner")
            }
        }
        .padding(12)
        .background(accent.opacity(0.10), in: RoundedRectangle(cornerRadius: 14))
        .overlay(
            RoundedRectangle(cornerRadius: 14)
                .strokeBorder(accent.opacity(0.25), lineWidth: 1)
        )
    }

    private var quickStartRail: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label("Quick Start", systemImage: "pin.fill")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                Text("1-tap start")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }

            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 10) {
                    ForEach(appState.quickAccessFrameworks) { framework in
                        let accent = iosCategoryAccent(framework.category)
                        Button {
                            appState.startSession(framework: framework)
                        } label: {
                            HStack(spacing: 9) {
                                Image(systemName: framework.iconName)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(accent)
                                    .frame(width: 28, height: 28)
                                    .background(accent.opacity(0.14), in: Circle())

                                VStack(alignment: .leading, spacing: 1) {
                                    Text(framework.name)
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(.primary)
                                        .lineLimit(1)
                                    Text("~\(framework.estimatedMinutes)m · \(framework.steps.count) steps")
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .padding(.horizontal, 11)
                            .padding(.vertical, 8)
                            .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 12))
                            .overlay(
                                RoundedRectangle(cornerRadius: 12)
                                    .strokeBorder(accent.opacity(0.2), lineWidth: 1)
                            )
                        }
                        .buttonStyle(.plain)
                        .contextMenu {
                            Button {
                                appState.startSession(framework: framework)
                            } label: {
                                Label("Start Voice Session", systemImage: "mic.fill")
                            }
                            Button {
                                appState.previewedFramework = framework
                            } label: {
                                Label("Preview Steps", systemImage: "list.bullet")
                            }
                            Button {
                                appState.togglePin(frameworkId: framework.id)
                            } label: {
                                Label(
                                    appState.isPinned(framework.id) ? "Unpin" : "Pin to Quick Start",
                                    systemImage: appState.isPinned(framework.id) ? "pin.slash" : "pin"
                                )
                            }
                        }
                    }
                }
                .scrollTargetLayout()
            }
            .scrollTargetBehavior(.viewAligned)
        }
    }

    private var filterPillsBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(FrameworkPickerFilter.allCases) { filter in
                    let isSelected = appState.frameworkFilter == filter
                    let count = FrameworkCatalog.count(
                        for: filter,
                        pinnedIds: appState.pinnedFrameworkIds,
                        usageStats: appState.frameworkUsageStats
                    )
                    let tint = filterAccent(filter)

                    Button {
                        withAnimation(.snappy(duration: 0.2)) {
                            appState.frameworkFilter = filter
                        }
                        UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: filter.systemImage)
                                .font(.caption2.weight(.semibold))
                            Text(filter.displayName)
                                .font(.caption.weight(.semibold))
                            if filter != .all {
                                Text("\(count)")
                                    .font(.caption2.monospacedDigit())
                                    .foregroundStyle(isSelected ? Color.white.opacity(0.85) : .secondary)
                            }
                        }
                        .padding(.horizontal, 11)
                        .padding(.vertical, 7)
                        .foregroundStyle(isSelected ? Color.white : Color.primary)
                        .background(
                            isSelected ? tint : Color(.secondarySystemBackground),
                            in: Capsule()
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var groupedFrameworkSections: some View {
        VStack(alignment: .leading, spacing: 20) {
            ForEach(FrameworkCategory.allCases) { category in
                let items = FrameworkCatalog.frameworks(in: category)
                let accent = iosCategoryAccent(category)
                if !items.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Label(category.displayName, systemImage: category.systemImage)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(accent)
                            Spacer()
                            Text("\(items.count)")
                                .font(.caption2.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }

                        LazyVStack(spacing: 10) {
                            ForEach(items) { framework in
                                frameworkCard(framework, accent: accent)
                            }
                        }
                    }
                }
            }
        }
    }

    private var flatFilteredList: some View {
        LazyVStack(spacing: 10) {
            ForEach(appState.filteredFrameworks) { framework in
                frameworkCard(framework, accent: iosCategoryAccent(framework.category))
            }
        }
    }

    private func frameworkCard(_ framework: ThinkingFramework, accent: Color) -> some View {
        let pinned = appState.isPinned(framework.id)
        return HStack(alignment: .center, spacing: 12) {
            Button {
                appState.previewedFramework = framework
            } label: {
                VStack(alignment: .leading, spacing: 7) {
                    HStack(spacing: 8) {
                        Image(systemName: framework.iconName)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(accent)
                            .frame(width: 28, height: 28)
                            .background(accent.opacity(0.14), in: RoundedRectangle(cornerRadius: 8))

                        Text(framework.name)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.primary)
                            .lineLimit(1)

                        if pinned {
                            Image(systemName: "pin.fill")
                                .font(.caption2)
                                .foregroundStyle(accent.opacity(0.8))
                        }
                    }

                    Text(framework.purpose)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)

                    HStack(spacing: 8) {
                        Text("~\(framework.estimatedMinutes) min · \(framework.steps.count) steps")
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(.secondary)

                        IOSMicroStepArc(count: framework.steps.count, accent: accent)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Button {
                appState.startSession(framework: framework)
            } label: {
                Image(systemName: "play.circle.fill")
                    .font(.title2)
                    .foregroundStyle(accent)
                    .frame(width: 40, height: 40)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Start \(framework.name)")
        }
        .padding(.horizontal, 13)
        .padding(.vertical, 11)
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 14))
        .contextMenu {
            Button {
                appState.startSession(framework: framework)
            } label: {
                Label("Start Voice Session", systemImage: "mic.fill")
            }
            Button {
                appState.previewedFramework = framework
            } label: {
                Label("Preview Steps", systemImage: "list.bullet")
            }
            Button {
                appState.togglePin(frameworkId: framework.id)
            } label: {
                Label(
                    pinned ? "Unpin from Quick Start" : "Pin to Quick Start",
                    systemImage: pinned ? "pin.slash" : "pin"
                )
            }
        }
    }

    @ViewBuilder
    private var emptyStateView: some View {
        if !appState.frameworkSearchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            ContentUnavailableView.search(text: appState.frameworkSearchText)
                .padding(.top, 28)
        } else {
            ContentUnavailableView {
                Label("No Matching Frameworks", systemImage: appState.frameworkFilter.systemImage)
            } description: {
                Text(
                    appState.frameworkFilter == .pinned
                    ? "Pin your favorite protocols from any card menu or preview sheet."
                    : "Complete or start a session to see recently used frameworks here."
                )
            } actions: {
                Button("Show All Frameworks") {
                    appState.frameworkFilter = .all
                }
                .buttonStyle(.borderedProminent)
            }
            .padding(.top, 28)
        }
    }

    private func filterAccent(_ filter: FrameworkPickerFilter) -> Color {
        switch filter {
        case .all: return .accentColor
        case .pinned: return .orange
        case .recent: return .teal
        case .quick: return .green
        case .category(let category): return iosCategoryAccent(category)
        }
    }
}

private struct IOSMicroStepArc: View {
    let count: Int
    let accent: Color

    var body: some View {
        HStack(spacing: 3) {
            ForEach(0..<count, id: \.self) { index in
                Capsule()
                    .fill(accent.opacity(0.35 + 0.45 * Double(index + 1) / Double(max(1, count))))
                    .frame(width: 11, height: 4)
            }
        }
        .accessibilityHidden(true)
    }
}

struct IOSFrameworkPreviewSheet: View {
    @Environment(\.dismiss) private var dismiss
    let framework: ThinkingFramework
    let isPinned: Bool
    let stats: FrameworkUsageStats?
    let onTogglePin: () -> Void
    let onStart: () -> Void

    var body: some View {
        let accent = iosCategoryAccent(framework.category)
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 8) {
                            Label(framework.category.displayName, systemImage: framework.category.systemImage)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(accent)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 4)
                                .background(accent.opacity(0.14), in: Capsule())

                            Spacer()

                            Text("~\(framework.estimatedMinutes) min · \(framework.steps.count) steps")
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }

                        Text(framework.purpose)
                            .font(.subheadline)
                            .foregroundStyle(.primary)
                            .fixedSize(horizontal: false, vertical: true)

                        if let stats, stats.completedCount > 0 {
                            HStack(spacing: 6) {
                                Image(systemName: "chart.line.uptrend.xyaxis")
                                    .font(.caption2)
                                    .foregroundStyle(accent)
                                Text("Completed \(stats.completedCount)×")
                                    .font(.caption.weight(.medium))
                                if let deltaText = stats.formattedDelta(for: framework.category.checkInStyle) {
                                    Text("· \(deltaText)")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 8))
                        }
                    }

                    Divider()

                    VStack(alignment: .leading, spacing: 12) {
                        Text("Step Arc")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.secondary)

                        ForEach(Array(framework.steps.enumerated()), id: \.element.id) { idx, step in
                            HStack(alignment: .top, spacing: 12) {
                                VStack(spacing: 0) {
                                    Text("\(step.stepNumber)")
                                        .font(.caption2.monospacedDigit().weight(.bold))
                                        .foregroundStyle(.white)
                                        .frame(width: 22, height: 22)
                                        .background(accent, in: Circle())
                                    if idx < framework.steps.count - 1 {
                                        Rectangle()
                                            .fill(accent.opacity(0.24))
                                            .frame(width: 2, height: 26)
                                            .padding(.vertical, 2)
                                    }
                                }

                                VStack(alignment: .leading, spacing: 3) {
                                    HStack(spacing: 6) {
                                        Text(step.roleBadge)
                                            .font(.caption2.weight(.semibold))
                                            .foregroundStyle(accent)
                                            .padding(.horizontal, 7)
                                            .padding(.vertical, 2)
                                            .background(accent.opacity(0.12), in: Capsule())

                                        Text(step.title)
                                            .font(.subheadline.weight(.semibold))
                                    }

                                    if let sample = step.explorationQuestions.first {
                                        Text(sample)
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                            .fixedSize(horizontal: false, vertical: true)
                                    }
                                }
                            }
                        }
                    }
                }
                .padding(18)
            }
            .navigationTitle(framework.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        onTogglePin()
                    } label: {
                        Image(systemName: isPinned ? "pin.fill" : "pin")
                            .foregroundStyle(isPinned ? accent : .secondary)
                    }
                    .accessibilityLabel(isPinned ? "Unpin framework" : "Pin framework")
                }

                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
            .safeAreaInset(edge: .bottom) {
                VStack(spacing: 0) {
                    Divider()
                    Button {
                        onStart()
                    } label: {
                        Label("Start Voice Session", systemImage: "mic.fill")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(accent)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 12)
                }
                .background(.ultraThinMaterial)
            }
        }
    }
}

struct IOSCompletionCheckInSheet: View {
    @Environment(\.dismiss) private var dismiss
    let detail: SessionDetail
    let onComplete: (Int?) -> Void

    @State private var postIntensity: Double = 4

    var body: some View {
        let style = detail.framework.category.checkInStyle
        return NavigationStack {
            Form {
                Section("Closure") {
                    if let pre = detail.session.intensityPre {
                        Text(style == .clarity
                             ? "Started at \(pre)/10. Where is your idea clarity right now?"
                             : "Started at \(pre)/10. Where is your intensity right now?")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    } else {
                        Text(style == .clarity
                             ? "How crisp and actionable does your idea feel after stepping through \(detail.framework.name)?"
                             : "How settled or intense do you feel after stepping through \(detail.framework.name)?")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    HStack {
                        Text("Post \(style.metricName)")
                        Spacer()
                        Text("\(Int(postIntensity))/10")
                            .monospacedDigit()
                            .bold()
                    }
                    Slider(value: $postIntensity, in: 1...10, step: 1)
                    HStack {
                        Text("1 \(style.lowAnchor)")
                        Spacer()
                        Text("5 \(style.midAnchor)")
                        Spacer()
                        Text("10 \(style.highAnchor)")
                    }
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                }

                Section {
                    Button("Complete Session") {
                        onComplete(Int(postIntensity))
                        dismiss()
                    }
                    .frame(maxWidth: .infinity, alignment: .center)
                    .fontWeight(.semibold)

                    Button("Skip & Complete") {
                        onComplete(nil)
                        dismiss()
                    }
                    .frame(maxWidth: .infinity, alignment: .center)
                }
            }
            .navigationTitle("Session Check-In")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") { dismiss() }
                }
            }
            .onAppear {
                let style = detail.framework.category.checkInStyle
                postIntensity = Double(style.defaultPostRating(fromPre: detail.session.intensityPre))
            }
        }
    }
}

struct IOSSettingsSheet: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var appState: IOSAppState

    private let availableModels = [
        "openai_whisper-tiny.en",
        "openai_whisper-base.en",
        "openai_whisper-small.en"
    ]

    var body: some View {
        NavigationStack {
            Form {
                Section("On-Device WhisperKit") {
                    Picker("Model", selection: $appState.selectedModelName) {
                        ForEach(availableModels, id: \.self) { model in
                            Text(model).tag(model)
                        }
                    }

                    LabeledContent("Status", value: appState.whisperState.statusText)

                    Button("Preload Model Now") {
                        appState.preloadWhisperModel()
                    }
                }

                Section("Audio") {
                    Toggle("Save audio clips (.wav)", isOn: $appState.saveAudioClips)
                    Toggle("Keep writing practice audio (.wav)", isOn: $appState.writingState.keepPracticeAudio)
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}

func iosCategoryAccent(_ category: FrameworkCategory) -> Color {
    switch category {
    case .worryManagement: return .indigo
    case .stressReset: return .green
    case .emotionalDiscovery: return .teal
    case .structuredThinking: return .orange
    case .ideaExploration: return .pink
    case .dailyClarity: return .purple
    }
}
