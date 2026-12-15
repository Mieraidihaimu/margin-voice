import SwiftUI
import MarginVoiceCore

public struct FrameworkLibrary: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Binding private var filter: FrameworkPickerFilter
    private let query: String
    private let items: [ThinkingFramework]
    private let shortcuts: [ThinkingFramework]
    private let pinned: Set<String>
    private let selected: String?
    private let start: (ThinkingFramework) -> Void
    private let preview: (ThinkingFramework) -> Void
    private let pin: (String) -> Void

    private static let topics = [FrameworkCategory.specificEmotions]
        + FrameworkCategory.allCases.filter { $0 != .specificEmotions }

    public init(filter: Binding<FrameworkPickerFilter>, query: String, items: [ThinkingFramework],
                shortcuts: [ThinkingFramework], pinned: [String], selected: String? = nil,
                start: @escaping (ThinkingFramework) -> Void, preview: @escaping (ThinkingFramework) -> Void,
                pin: @escaping (String) -> Void) {
        _filter = filter
        self.query = query.trimmingCharacters(in: .whitespacesAndNewlines)
        self.items = items
        self.shortcuts = shortcuts
        self.pinned = Set(pinned)
        self.selected = selected
        self.start = start
        self.preview = preview
        self.pin = pin
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            if filter == .all && query.isEmpty && !shortcuts.isEmpty {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Quick start")
                        .font(.headline)
                        .foregroundStyle(Studio.ink)
                        .accessibilityAddTraits(.isHeader)
                    ScrollView(.horizontal) {
                        HStack(spacing: 14) {
                            ForEach(shortcuts) { guide in
                                Button { start(guide) } label: {
                                    QuickStartLabel(guide: guide)
                                }
                                .buttonStyle(.plain)
                                .accessibilityHint("Start session")
                                .contextMenu { actions(guide) }
                                .containerRelativeFrame(.horizontal) { width, _ in
                                    if dynamicTypeSize.isAccessibilitySize { return width }
                                    if width >= 620 { return (width - 28) / 3 }
                                    if width >= 480 { return (width - 14) / 2 }
                                    return shortcuts.count == 1 ? width : width - 29
                                }
                            }
                        }
                        .scrollTargetLayout()
                    }
                    .scrollTargetBehavior(.viewAligned)
                    .scrollIndicators(.hidden)
                }
            }

            filters

            if items.isEmpty {
                if !query.isEmpty {
                    ContentUnavailableView {
                        Label("No matching guides", systemImage: "magnifyingglass")
                    } description: {
                        Text("Try a different feeling or topic.")
                    } actions: {
                        if filter != .all {
                            Button("Search all guides") { filter = .all }
                        }
                    }
                } else {
                    ContentUnavailableView {
                        Label(filter == .pinned ? "No pinned guides" : "No recent guides", systemImage: filter.systemImage)
                    } description: {
                        Text(filter == .pinned ? "Open a guide and select the pin to keep it in Quick Start." : "Guides you use will appear here.")
                    } actions: {
                        Button("Show all guides") { filter = .all }
                    }
                }
            } else if filter == .all && query.isEmpty {
                ForEach(Self.topics) { category in
                    section(category.displayName, items.filter { $0.category == category })
                }
            } else {
                section(filter == .all ? "Search results" : filter.displayName, items)
            }
        }
    }

    private var filters: some View {
        HStack(spacing: 8) {
            ViewThatFits(in: .horizontal) {
                filterButtons
                ScrollView(.horizontal, showsIndicators: false) { filterButtons }
            }
            Spacer(minLength: 0)
            Menu {
                Picker("Filter by topic", selection: Binding(
                    get: {
                        if case .category = filter { return filter }
                        return .all
                    },
                    set: { filter = $0 }
                )) {
                    Text("All topics").tag(FrameworkPickerFilter.all)
                    ForEach(Self.topics) { topic in
                        Label(topic.displayName, systemImage: topic.systemImage)
                            .tag(FrameworkPickerFilter.category(topic))
                    }
                }
                .pickerStyle(.inline)
            } label: {
                HStack {
                    #if os(macOS)
                    Text("Topics")
                    #endif
                    Image(systemName: "slider.horizontal.3")
                        .font(.body.weight(.medium))
                }
                .foregroundStyle(Studio.accent)
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
            }
            .menuStyle(.borderlessButton)
            .fixedSize()
            .accessibilityLabel("Filter by topic")
        }
    }

    private var filterButtons: some View {
        HStack(spacing: 7) {
            ForEach([FrameworkPickerFilter.all, .pinned, .recent, .quick]) { choice in
                Button { filter = choice } label: {
                    Text(choice.displayName).studioFilter(selected: choice == filter)
                }
                .buttonStyle(.plain)
            }
        }
        .fixedSize()
    }

    private func section(_ title: String, _ guides: [ThinkingFramework]) -> some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack(spacing: 8) {
                Text(title)
                    .font(.headline)
                    .foregroundStyle(Studio.ink)
                    .accessibilityAddTraits(.isHeader)
                Text("\(guides.count)")
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(Studio.secondary)
            }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 280), spacing: 14, alignment: .top)], spacing: 12) {
                ForEach(guides) { guide in
                    GuideCard(guide: guide, pinned: pinned.contains(guide.id), selected: selected == guide.id,
                              preview: { preview(guide) }, start: { start(guide) })
                        .contextMenu { actions(guide) }
                }
            }
        }
    }

    @ViewBuilder
    private func actions(_ guide: ThinkingFramework) -> some View {
        Button("Start session", systemImage: "play.fill") { start(guide) }
        Button("Preview steps", systemImage: "list.bullet") { preview(guide) }
        let saved = pinned.contains(guide.id)
        Button(saved ? "Unpin" : "Pin to Quick Start", systemImage: saved ? "pin.slash" : "pin") { pin(guide.id) }
    }
}

private struct QuickStartLabel: View {
    let guide: ThinkingFramework

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 68)
            HStack(alignment: .bottom, spacing: 8) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(guide.name)
                        .font(.system(.title3, design: .serif, weight: .semibold))
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(guide.duration)
                        .font(.subheadline.weight(.medium))
                }
                Spacer(minLength: 0)
                Image(systemName: "play.fill")
                    .font(.subheadline.bold())
                    .padding(.leading, 2)
                    .frame(width: 35, height: 35)
                    .background(.white.opacity(0.2), in: Circle())
                    .overlay(Circle().strokeBorder(.white.opacity(0.5)))
                    .accessibilityHidden(true)
            }
            .foregroundStyle(.white)
            .padding(17)
        }
        .frame(maxWidth: .infinity, minHeight: 166)
        .background {
            Landscape.forCategory(guide.category)
                .overlay(LinearGradient(stops: [
                    .init(color: .clear, location: 0.25),
                    .init(color: .black.opacity(0.48), location: 0.60),
                    .init(color: .black.opacity(0.70), location: 1)
                ], startPoint: .top, endPoint: .bottom))
        }
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .contentShape(Rectangle())
    }
}

private struct GuideCard: View {
    let guide: ThinkingFramework
    let pinned: Bool
    let selected: Bool
    let preview: () -> Void
    let start: () -> Void
    @State private var hovered = false

    var body: some View {
        let color = Studio.color(for: guide.category)
        HStack(spacing: 0) {
            Button(action: preview) {
                HStack(alignment: .top, spacing: 13) {
                    Image(systemName: guide.iconName)
                        .font(.title3.weight(.medium))
                        .frame(width: 40, height: 40)
                        .foregroundStyle(color)
                        .background(color.opacity(0.11), in: Circle())
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 6) {
                        Text(guide.name)
                            .font(.system(.headline, design: .serif, weight: .semibold))
                            .foregroundStyle(Studio.ink)
                        Text(guide.summary)
                            .font(.subheadline)
                            .foregroundStyle(Studio.secondary)
                        HStack(spacing: 6) {
                            Image(systemName: "clock")
                            Text(guide.duration)
                            if pinned {
                                Image(systemName: "pin.fill")
                                    .accessibilityLabel("Pinned")
                            }
                        }
                        .padding(.top, 3)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(color)
                    }
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.vertical, 16)
                .padding(.leading, 16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .accessibilityHint("Preview steps")
            .help("Preview steps")
            Button(action: start) {
                Image(systemName: "play.fill")
                    .font(.caption.weight(.semibold))
                    .padding(.leading, 2)
                    .foregroundStyle(Studio.accent)
                    .frame(width: 32, height: 32)
                    .background(Studio.muted, in: Circle())
                    .frame(width: 48, height: 48)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("Start \(guide.name)")
            .help("Start session")
            .padding(.trailing, 6)
        }
        .buttonStyle(.plain)
        .frame(maxHeight: .infinity, alignment: .top)
        .studioCard(highlighted: selected || hovered)
        .onHover { hovered = $0 }
    }
}

private extension ThinkingFramework {
    var duration: String { "\(estimatedMinutes) min · \(steps.count) steps" }

    var summary: String {
        switch id {
        case "cbt-thought-record": return "Separate what happened from what you fear it means."
        case "decatastrophizing-control-audit": return "Make a plan for the worst case and see what you can control."
        case "cognitive-defusion": return "Step back from a thought that keeps looping."
        case "somatic-vocal-reset": return "Use your breath and voice to release tension."
        case "midday-overwhelm-triage": return "Sort through competing demands and pick one next step."
        case "rain-emotional-check-in": return "Notice a difficult feeling and give it some space."
        case "affect-labeling-values": return "Name what you feel and the need behind it."
        case "ifs-parts-unblending": return "Listen to the part of you that feels stuck."
        case "nvc-friction-self-empathy": return "Turn frustration into a clear request."
        case "pre-mortem-second-order": return "Imagine how a plan could fail before you commit."
        case "first-principles": return "Rebuild a problem from what you know for sure."
        case "temporal-distancing-10-10-10": return "Consider a choice in ten minutes, months and years."
        case "inversion-anti-goal-audit": return "Spot the habits that could get in your way."
        case "seed-unpacking": return "Put a half-formed idea into words."
        case "lateral-collision": return "Borrow an idea from an unrelated field."
        case "thesis-steelman-critique": return "Test a claim against its strongest objection."
        case "minimum-viable-bet": return "Find the smallest way to test an idea."
        case "evening-brain-dump": return "Set unfinished thoughts aside for the night."
        default: return purpose
        }
    }
}
