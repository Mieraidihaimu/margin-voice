import MarginVoiceCore
import SwiftUI

struct FrameworkPickerView: View {
    @ObservedObject var appState: AppState

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 26) {
                headerSection

                ForEach(FrameworkCategory.allCases) { category in
                    let items = FrameworkCatalog.frameworks(in: category)
                    if !items.isEmpty {
                        VStack(alignment: .leading, spacing: 12) {
                            Label(category.displayName, systemImage: category.systemImage)
                                .font(.title3.weight(.semibold))
                                .foregroundStyle(categoryAccent(category))

                            LazyVGrid(
                                columns: [GridItem(.adaptive(minimum: 310, maximum: 440), spacing: 14)],
                                spacing: 14
                            ) {
                                ForEach(items) { framework in
                                    FrameworkCardView(
                                        framework: framework,
                                        accent: categoryAccent(category),
                                        onStart: {
                                            appState.startSession(framework: framework)
                                        }
                                    )
                                }
                            }
                        }
                    }
                }
            }
            .padding(28)
            .frame(maxWidth: 1040, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .background(Color(nsColor: .textBackgroundColor))
    }

    private var headerSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Choose a Thinking Framework")
                .font(.largeTitle.bold())
            Text("Articulate step by step out loud with Option–Space (or Control–Shift–Space). Each framework guides you along a visual timeline with focused exploration questions.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

private struct FrameworkCardView: View {
    let framework: ThinkingFramework
    let accent: Color
    let onStart: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top) {
                Image(systemName: framework.iconName)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(accent)
                    .frame(width: 36, height: 36)
                    .background(accent.opacity(0.14), in: RoundedRectangle(cornerRadius: 10))

                VStack(alignment: .leading, spacing: 2) {
                    Text(framework.name)
                        .font(.headline)
                    Text("\(framework.steps.count) steps · ~\(framework.estimatedMinutes) min")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()
            }

            Text(framework.purpose)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .lineLimit(3)

            // Mini timeline preview of step badges
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(framework.steps) { step in
                        HStack(spacing: 4) {
                            Text("\(step.stepNumber).")
                                .font(.caption2.monospacedDigit().weight(.bold))
                                .foregroundStyle(accent)
                            Text(step.roleBadge)
                                .font(.caption2.weight(.medium))
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Color.secondary.opacity(0.1), in: Capsule())
                    }
                }
            }

            HStack {
                Spacer()
                Button(action: onStart) {
                    Label("Start Session", systemImage: "mic.fill")
                }
                .buttonStyle(.borderedProminent)
                .tint(accent)
                .controlSize(.small)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 14))
        .overlay(
            RoundedRectangle(cornerRadius: 14)
                .strokeBorder(accent.opacity(0.22), lineWidth: 1)
        )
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
