import MarginVoiceUI
import MarginVoiceCore
import SwiftUI

struct FrameworkPickerView: View {
    @ObservedObject var appState: AppState

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                StudioHeading("Decompress", "Choose a guide to explore a thought or feeling, in writing or out loud.")

                if appState.frameworkFilter == .all, let candidate = appState.resumeCandidate,
                   appState.frameworkSearchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    resumeBanner(candidate)
                }

                FrameworkLibrary(
                    filter: $appState.frameworkFilter,
                    query: appState.frameworkSearchText,
                    items: appState.filteredFrameworks,
                    shortcuts: appState.quickAccessFrameworks,
                    pinned: appState.pinnedFrameworkIds,
                    selected: appState.isFrameworkInspectorPresented ? appState.inspectedFramework?.id : nil,
                    start: { appState.startSession(framework: $0) },
                    preview: { framework in
                        appState.inspectedFramework = framework
                        appState.isFrameworkInspectorPresented = true
                    },
                    pin: appState.togglePin
                )
            }
            .padding(28)
            .frame(maxWidth: 1080, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .background(Studio.paper)
        .searchable(
            text: $appState.frameworkSearchText,
            prompt: "Search guides or feelings"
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
                            .font(.system(.title2, design: .serif, weight: .bold))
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
                    Text("Steps")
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
                    Label("Start session", systemImage: "play.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(Studio.evergreen)
                .controlSize(.large)
                .keyboardShortcut(.return, modifiers: .command)
                .padding(14)
            }
            .background(.regularMaterial)
        }
    }
}

func categoryAccent(_ category: FrameworkCategory) -> Color {
    Studio.color(for: category)
}
