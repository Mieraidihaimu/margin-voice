import MarginVoiceCore
import SwiftUI

struct FrameworkPickerView: View {
    @ObservedObject var appState: AppState

    private var isDefaultBrowseMode: Bool {
        appState.frameworkFilter == .all
            && appState.frameworkSearchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                headerSection

                if let candidate = appState.resumeCandidate,
                   appState.frameworkSearchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    resumeBanner(candidate)
                }

                if isDefaultBrowseMode && !appState.quickAccessFrameworks.isEmpty {
                    quickStartSection
                }

                filterBar

                if appState.filteredFrameworks.isEmpty {
                    emptyStateView
                } else if isDefaultBrowseMode {
                    groupedGridSections
                } else {
                    flatFilteredGrid
                }
            }
            .padding(28)
            .frame(maxWidth: 1080, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .background(Color(nsColor: .textBackgroundColor))
        .searchable(
            text: $appState.frameworkSearchText,
            prompt: "Search frameworks or how you feel (e.g. spiral, stuck, calm)..."
        )
        .inspector(isPresented: $appState.isFrameworkInspectorPresented) {
            Group {
                if let framework = appState.inspectedFramework ?? appState.filteredFrameworks.first ?? appState.frameworks.first {
                    MacFrameworkInspectorView(
                        framework: framework,
                        isPinned: appState.isPinned(framework.id),
                        stats: appState.frameworkUsageStats[framework.id],
                        onTogglePin: { appState.togglePin(frameworkId: framework.id) },
                        onStart: { appState.startSession(framework: framework) }
                    )
                } else {
                    ContentUnavailableView(
                        "Select a Framework",
                        systemImage: "sidebar.right",
                        description: Text("Click any card to preview its step arc and sample questions.")
                    )
                }
            }
            .inspectorColumnWidth(min: 290, ideal: 330, max: 390)
        }
        .toolbar {
            ToolbarItem(placement: .automatic) {
                Button {
                    appState.isFrameworkInspectorPresented.toggle()
                } label: {
                    Label("Framework Inspector", systemImage: "sidebar.right")
                }
                .help("Toggle step preview inspector")
            }
        }
        .background {
            keyboardShortcutButtons
        }
    }

    private var headerSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Choose a Thinking Framework")
                .font(.largeTitle.bold())
            Text("Click a card to inspect its step arc, double-click or press ▶ for 1-click start, or hold Option–Space anytime while in a session.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func resumeBanner(_ candidate: ResumeSessionCandidate) -> some View {
        let accent = categoryAccent(candidate.framework.category)
        return HStack(spacing: 14) {
            Image(systemName: candidate.framework.iconName)
                .font(.title3.weight(.semibold))
                .foregroundStyle(accent)
                .frame(width: 36, height: 36)
                .background(accent.opacity(0.14), in: RoundedRectangle(cornerRadius: 10))

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 8) {
                    Text("Continue \(candidate.framework.name)")
                        .font(.headline)
                    Text("Step \(candidate.currentStepNumber) of \(candidate.totalSteps)")
                        .font(.caption.monospacedDigit().weight(.semibold))
                        .foregroundStyle(accent)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2)
                        .background(accent.opacity(0.12), in: Capsule())
                }
                Text(candidate.session.title)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer()

            Button("Resume Session") {
                appState.openSession(id: candidate.session.id)
            }
            .buttonStyle(.borderedProminent)
            .tint(accent)

            Button {
                withAnimation(.easeInOut(duration: 0.18)) {
                    appState.dismissResumeCandidate()
                }
            } label: {
                Image(systemName: "xmark")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 24, height: 24)
            }
            .buttonStyle(.plain)
            .help("Dismiss resume suggestion")
        }
        .padding(14)
        .background(accent.opacity(0.08), in: RoundedRectangle(cornerRadius: 14))
        .overlay(
            RoundedRectangle(cornerRadius: 14)
                .strokeBorder(accent.opacity(0.24), lineWidth: 1)
        )
    }

    private var quickStartSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("Quick Start", systemImage: "pin.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                Text("1-click launch")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(appState.quickAccessFrameworks) { framework in
                        let accent = categoryAccent(framework.category)
                        Button {
                            appState.startSession(framework: framework)
                        } label: {
                            HStack(spacing: 10) {
                                Image(systemName: framework.iconName)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(accent)
                                    .frame(width: 28, height: 28)
                                    .background(accent.opacity(0.14), in: Circle())

                                VStack(alignment: .leading, spacing: 1) {
                                    Text(framework.name)
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(.primary)
                                    Text("~\(framework.estimatedMinutes) min · \(framework.steps.count) steps")
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                }

                                Image(systemName: "play.fill")
                                    .font(.caption2)
                                    .foregroundStyle(accent)
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
                            .overlay(
                                RoundedRectangle(cornerRadius: 12)
                                    .strokeBorder(accent.opacity(0.22), lineWidth: 1)
                            )
                        }
                        .buttonStyle(.plain)
                        .contextMenu {
                            Button("Start Voice Session") {
                                appState.startSession(framework: framework)
                            }
                            Button("Inspect Steps") {
                                appState.inspectedFramework = framework
                                appState.isFrameworkInspectorPresented = true
                            }
                            Button(appState.isPinned(framework.id) ? "Unpin" : "Pin to Quick Start") {
                                appState.togglePin(frameworkId: framework.id)
                            }
                        }
                    }
                }
            }
        }
    }

    private var filterBar: some View {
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
                        withAnimation(.snappy(duration: 0.18)) {
                            appState.frameworkFilter = filter
                        }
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
                        .padding(.vertical, 6)
                        .foregroundStyle(isSelected ? Color.white : Color.primary)
                        .background(
                            isSelected ? tint : Color(nsColor: .controlBackgroundColor),
                            in: Capsule()
                        )
                        .overlay(
                            Capsule()
                                .strokeBorder(isSelected ? Color.clear : Color.secondary.opacity(0.2), lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var groupedGridSections: some View {
        VStack(alignment: .leading, spacing: 24) {
            ForEach(FrameworkCategory.allCases) { category in
                let items = FrameworkCatalog.frameworks(in: category)
                if !items.isEmpty {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(spacing: 8) {
                            Label(category.displayName, systemImage: category.systemImage)
                                .font(.title3.weight(.semibold))
                                .foregroundStyle(categoryAccent(category))
                            Text("\(items.count)")
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }

                        frameworkGrid(items: items)
                    }
                }
            }
        }
    }

    private var flatFilteredGrid: some View {
        frameworkGrid(items: appState.filteredFrameworks)
    }

    private func frameworkGrid(items: [ThinkingFramework]) -> some View {
        LazyVGrid(
            columns: [GridItem(.adaptive(minimum: 270, maximum: 360), spacing: 14)],
            spacing: 14
        ) {
            ForEach(items) { framework in
                let accent = categoryAccent(framework.category)
                let isSelected = appState.isFrameworkInspectorPresented
                    && appState.inspectedFramework?.id == framework.id
                let isPinned = appState.isPinned(framework.id)

                FrameworkCardView(
                    framework: framework,
                    accent: accent,
                    isSelected: isSelected,
                    isPinned: isPinned,
                    onInspect: {
                        appState.inspectedFramework = framework
                        appState.isFrameworkInspectorPresented = true
                    },
                    onStart: {
                        appState.startSession(framework: framework)
                    },
                    onTogglePin: {
                        appState.togglePin(frameworkId: framework.id)
                    }
                )
            }
        }
    }

    @ViewBuilder
    private var emptyStateView: some View {
        if !appState.frameworkSearchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            ContentUnavailableView.search(text: appState.frameworkSearchText)
                .frame(maxWidth: .infinity)
                .padding(.top, 36)
        } else {
            ContentUnavailableView {
                Label("No Matching Frameworks", systemImage: appState.frameworkFilter.systemImage)
            } description: {
                Text(
                    appState.frameworkFilter == .pinned
                    ? "Pin your favorite protocols from any card menu or the inspector."
                    : "Start or complete a session to see recently used frameworks here."
                )
            } actions: {
                Button("Show All Frameworks") {
                    appState.frameworkFilter = .all
                }
                .buttonStyle(.borderedProminent)
            }
            .frame(maxWidth: .infinity)
            .padding(.top, 36)
        }
    }

    private var keyboardShortcutButtons: some View {
        VStack {
            Button("All Frameworks") { appState.frameworkFilter = .all }
                .keyboardShortcut("0", modifiers: .command)
            ForEach(Array(FrameworkCategory.allCases.enumerated()), id: \.element.id) { index, category in
                Button(category.displayName) {
                    appState.frameworkFilter = .category(category)
                }
                .keyboardShortcut(KeyEquivalent(Character("\(index + 1)")), modifiers: .command)
            }
            Button("Pin Inspected Framework") {
                if let fw = appState.inspectedFramework {
                    appState.togglePin(frameworkId: fw.id)
                }
            }
            .keyboardShortcut("p", modifiers: .command)
            Button("Toggle Framework Inspector") {
                appState.isFrameworkInspectorPresented.toggle()
            }
            .keyboardShortcut("i", modifiers: [.command, .option])
        }
        .frame(width: 0, height: 0)
        .opacity(0)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func filterAccent(_ filter: FrameworkPickerFilter) -> Color {
        switch filter {
        case .all: return .accentColor
        case .pinned: return .orange
        case .recent: return .teal
        case .quick: return .green
        case .category(let category): return categoryAccent(category)
        }
    }
}

private struct FrameworkCardView: View {
    let framework: ThinkingFramework
    let accent: Color
    let isSelected: Bool
    let isPinned: Bool
    let onInspect: () -> Void
    let onStart: () -> Void
    let onTogglePin: () -> Void

    @State private var isHovered = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center, spacing: 10) {
                Image(systemName: framework.iconName)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(accent)
                    .frame(width: 30, height: 30)
                    .background(accent.opacity(0.14), in: RoundedRectangle(cornerRadius: 8))

                Text(framework.name)
                    .font(.headline)
                    .lineLimit(1)

                if isPinned {
                    Image(systemName: "pin.fill")
                        .font(.caption2)
                        .foregroundStyle(accent.opacity(0.8))
                }

                Spacer(minLength: 4)

                Button(action: onStart) {
                    Image(systemName: "play.circle.fill")
                        .font(.title3)
                        .foregroundStyle(isHovered ? accent : accent.opacity(0.7))
                }
                .buttonStyle(.plain)
                .help("Start \(framework.name) immediately")
                .opacity(isHovered || isSelected ? 1 : 0.72)
            }

            Text(framework.purpose)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 8) {
                Text("~\(framework.estimatedMinutes) min · \(framework.steps.count) steps")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)

                Spacer()

                MacMicroStepArc(count: framework.steps.count, accent: accent)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            isSelected ? accent.opacity(0.08) : Color(nsColor: .controlBackgroundColor),
            in: RoundedRectangle(cornerRadius: 14)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14)
                .strokeBorder(
                    isSelected ? accent : (isHovered ? accent.opacity(0.45) : accent.opacity(0.18)),
                    lineWidth: isSelected ? 1.5 : 1
                )
        )
        .contentShape(RoundedRectangle(cornerRadius: 14))
        .onHover { hovering in
            isHovered = hovering
        }
        .onTapGesture(count: 2) {
            onStart()
        }
        .onTapGesture(count: 1) {
            onInspect()
        }
        .contextMenu {
            Button("Start Voice Session") { onStart() }
            Button("Inspect Steps") { onInspect() }
            Divider()
            Button(isPinned ? "Unpin from Quick Start" : "Pin to Quick Start") {
                onTogglePin()
            }
        }
    }
}

private struct MacMicroStepArc: View {
    let count: Int
    let accent: Color

    var body: some View {
        HStack(spacing: 3) {
            ForEach(0..<count, id: \.self) { index in
                Capsule()
                    .fill(accent.opacity(0.35 + 0.45 * Double(index + 1) / Double(max(1, count))))
                    .frame(width: 12, height: 4)
            }
        }
        .accessibilityHidden(true)
    }
}

private struct MacFrameworkInspectorView: View {
    let framework: ThinkingFramework
    let isPinned: Bool
    let stats: FrameworkUsageStats?
    let onTogglePin: () -> Void
    let onStart: () -> Void

    var body: some View {
        let accent = categoryAccent(framework.category)
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .center) {
                    Label(framework.category.displayName, systemImage: framework.category.systemImage)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(accent)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(accent.opacity(0.14), in: Capsule())

                    Spacer()

                    Button(action: onTogglePin) {
                        Label(isPinned ? "Pinned" : "Pin", systemImage: isPinned ? "pin.fill" : "pin")
                            .font(.caption.weight(.medium))
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .tint(isPinned ? accent : .secondary)
                    .help("Pin or unpin from Quick Start (⌘P)")
                }

                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: framework.iconName)
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(accent)
                        .frame(width: 36, height: 36)
                        .background(accent.opacity(0.14), in: RoundedRectangle(cornerRadius: 10))

                    VStack(alignment: .leading, spacing: 2) {
                        Text(framework.name)
                            .font(.title3.weight(.bold))
                        Text("~\(framework.estimatedMinutes) min · \(framework.steps.count) steps")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                }

                Text(framework.purpose)
                    .font(.subheadline)
                    .foregroundStyle(.primary)
                    .fixedSize(horizontal: false, vertical: true)

                if let stats, stats.completedCount > 0 {
                    HStack(spacing: 6) {
                        Image(systemName: "chart.line.uptrend.xyaxis")
                            .font(.caption)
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
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 8))
                }

                Divider()

                VStack(alignment: .leading, spacing: 12) {
                    Text("Step Arc")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)

                    ForEach(Array(framework.steps.enumerated()), id: \.element.id) { idx, step in
                        HStack(alignment: .top, spacing: 10) {
                            VStack(spacing: 0) {
                                Text("\(step.stepNumber)")
                                    .font(.caption2.monospacedDigit().weight(.bold))
                                    .foregroundStyle(.white)
                                    .frame(width: 20, height: 20)
                                    .background(accent, in: Circle())

                                if idx < framework.steps.count - 1 {
                                    Rectangle()
                                        .fill(accent.opacity(0.24))
                                        .frame(width: 2, height: 24)
                                        .padding(.vertical, 2)
                                }
                            }

                            VStack(alignment: .leading, spacing: 3) {
                                HStack(spacing: 6) {
                                    Text(step.roleBadge)
                                        .font(.caption2.weight(.semibold))
                                        .foregroundStyle(accent)
                                        .padding(.horizontal, 6)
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
            .padding(16)
        }
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 0) {
                Divider()
                Button(action: onStart) {
                    Label("Start Voice Session", systemImage: "mic.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(accent)
                .controlSize(.large)
                .keyboardShortcut(.return, modifiers: .command)
                .padding(14)
            }
            .background(.regularMaterial)
        }
    }
}

func categoryAccent(_ category: FrameworkCategory) -> Color {
    switch category {
    case .worryManagement: return .indigo
    case .stressReset: return .green
    case .emotionalDiscovery: return .teal
    case .structuredThinking: return .orange
    case .ideaExploration: return .pink
    case .dailyClarity: return .purple
    }
}
