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
                                            appState.pendingFrameworkForStart = framework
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
        .sheet(item: $appState.pendingFrameworkForStart) { framework in
            StartSessionCheckInSheet(framework: framework) { title, preIntensity in
                appState.startSession(framework: framework, customTitle: title, intensityPre: preIntensity)
            }
        }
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

struct StartSessionCheckInSheet: View {
    @Environment(\.dismiss) private var dismiss
    let framework: ThinkingFramework
    let onBegin: (String?, Int?) -> Void

    @State private var topicTitle: String = ""
    @State private var includeIntensity: Bool = true
    @State private var intensityValue: Double = 6

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 10) {
                Image(systemName: framework.iconName)
                    .font(.title2)
                    .foregroundStyle(categoryAccent(framework.category))
                VStack(alignment: .leading, spacing: 2) {
                    Text(framework.name)
                        .font(.title3.weight(.semibold))
                    Text(framework.category.displayName)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            TextField("Optional topic (e.g., Launch anxiety, Q1 architecture call)", text: $topicTitle)
                .textFieldStyle(.roundedBorder)

            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Toggle("Log starting emotional intensity (1–10)", isOn: $includeIntensity)
                        .font(.subheadline.weight(.medium))
                    Spacer()
                    if includeIntensity {
                        Text("\(Int(intensityValue))/10")
                            .font(.subheadline.monospacedDigit().weight(.bold))
                            .foregroundStyle(categoryAccent(framework.category))
                    }
                }

                if includeIntensity {
                    Slider(value: $intensityValue, in: 1...10, step: 1)
                    HStack {
                        Text("1 Calm")
                        Spacer()
                        Text("5 Tense")
                        Spacer()
                        Text("10 Overwhelmed")
                    }
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                }
            }
            .padding(12)
            .background(Color.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))

            HStack {
                Button("Skip Check-In & Start") {
                    onBegin(topicTitle, nil)
                    dismiss()
                }
                .buttonStyle(.borderless)

                Spacer()

                Button("Cancel") {
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)

                Button("Begin Timeline") {
                    onBegin(topicTitle, includeIntensity ? Int(intensityValue) : nil)
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(22)
        .frame(width: 470)
    }
}

func categoryAccent(_ category: FrameworkCategory) -> Color {
    switch category {
    case .worryManagement: return .indigo
    case .emotionalDiscovery: return .teal
    case .structuredThinking: return .orange
    case .dailyClarity: return .purple
    }
}
