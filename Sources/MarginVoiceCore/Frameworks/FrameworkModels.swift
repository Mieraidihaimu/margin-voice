import Foundation
import GRDB

public enum CheckInStyle: String, Codable, Sendable {
    case intensity
    case clarity
    case emotionalClarity

    public var metricName: String {
        switch self {
        case .intensity: return "Intensity"
        case .clarity: return "Clarity"
        case .emotionalClarity: return "Emotional Clarity"
        }
    }

    public var lowAnchor: String {
        switch self {
        case .intensity: return "Calm"
        case .clarity: return "Foggy hunch"
        case .emotionalClarity: return "Hard to name"
        }
    }

    public var midAnchor: String {
        switch self {
        case .intensity: return "Moderate"
        case .clarity: return "Taking shape"
        case .emotionalClarity: return "Some sense"
        }
    }

    public var highAnchor: String {
        switch self {
        case .intensity: return "Intense"
        case .clarity: return "Crisp & actionable"
        case .emotionalClarity: return "Clear to me"
        }
    }

    public var ratingQuestion: String {
        switch self {
        case .intensity: return "How strong is the feeling or tension right now?"
        case .clarity: return "How crisp and actionable does your idea feel right now?"
        case .emotionalClarity: return "How well do you understand what you’re feeling right now?"
        }
    }

    public func completionPrompt(fromPre pre: Int?) -> String {
        let question = ratingQuestion
        guard let pre else { return question }
        return "You started at \(pre)/10 for \(metricName.lowercased()). \(question)"
    }

    public func ratingOptionLabel(_ rating: Int) -> String {
        switch rating {
        case 1: return "\(rating)/10 · \(lowAnchor)"
        case 5: return "\(rating)/10 · \(midAnchor)"
        case 10: return "\(rating)/10 · \(highAnchor)"
        default: return "\(rating)/10"
        }
    }

    public var exportMetricKey: String {
        switch self {
        case .intensity, .clarity: return rawValue
        case .emotionalClarity: return "emotional_clarity"
        }
    }

    public var exportShiftLabel: String {
        switch self {
        case .intensity: return "Emotional Shift"
        case .clarity: return "Clarity Shift"
        case .emotionalClarity: return "Emotional Clarity Shift"
        }
    }

    public var exportInitialLabel: String {
        switch self {
        case .intensity: return "Initial Intensity"
        case .clarity: return "Initial Clarity"
        case .emotionalClarity: return "Initial Emotional Clarity"
        }
    }

    public var exportTakeawayLabel: String {
        switch self {
        case .intensity, .emotionalClarity: return "Takeaway"
        case .clarity: return "Core Thesis & Next Move"
        }
    }

    public func isPositiveShift(pre: Int, post: Int) -> Bool {
        switch self {
        case .intensity: return post < pre
        case .clarity, .emotionalClarity: return post > pre
        }
    }

    public func isSignificantShift(delta: Int) -> Bool {
        switch self {
        case .intensity: return delta <= -2
        case .clarity, .emotionalClarity: return delta >= 2
        }
    }

    public func defaultPostRating(fromPre pre: Int?) -> Int {
        switch self {
        case .intensity: return pre.map { max(1, $0 - 2) } ?? 4
        case .clarity: return pre.map { min(10, $0 + 2) } ?? 7
        case .emotionalClarity: return pre ?? 5
        }
    }
}

public enum FrameworkCategory: String, Codable, CaseIterable, Sendable, Identifiable {
    case worryManagement = "worry_management"
    case stressReset = "stress_reset"
    case emotionalDiscovery = "emotional_discovery"
    case structuredThinking = "structured_thinking"
    case ideaExploration = "idea_exploration"
    case dailyClarity = "daily_clarity"
    case specificEmotions = "specific_emotions"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .worryManagement: return "Worry Management"
        case .stressReset: return "Stress Reset"
        case .emotionalDiscovery: return "Emotional Discovery"
        case .structuredThinking: return "Structured Thinking"
        case .ideaExploration: return "Idea Exploration"
        case .dailyClarity: return "Daily Clarity"
        case .specificEmotions: return "Specific Emotions"
        }
    }

    public var systemImage: String {
        switch self {
        case .worryManagement: return "shield.lefthalf.filled"
        case .stressReset: return "wind"
        case .emotionalDiscovery: return "heart.text.square"
        case .structuredThinking: return "point.3.connected.trianglepath.dotted"
        case .ideaExploration: return "sparkles"
        case .dailyClarity: return "moon.stars"
        case .specificEmotions: return "heart.circle"
        }
    }

    public var checkInStyle: CheckInStyle {
        switch self {
        case .ideaExploration: return .clarity
        case .specificEmotions: return .emotionalClarity
        case .worryManagement, .stressReset, .emotionalDiscovery, .structuredThinking, .dailyClarity:
            return .intensity
        }
    }
}

public struct FrameworkStepTemplate: Codable, Hashable, Identifiable, Sendable {
    public let id: String
    public let stepNumber: Int
    public let title: String
    public let roleBadge: String
    public let explorationQuestions: [String]
    public let articulationCue: String

    public init(
        id: String,
        stepNumber: Int,
        title: String,
        roleBadge: String,
        explorationQuestions: [String],
        articulationCue: String
    ) {
        self.id = id
        self.stepNumber = stepNumber
        self.title = title
        self.roleBadge = roleBadge
        self.explorationQuestions = explorationQuestions
        self.articulationCue = articulationCue
    }
}

public struct ThinkingFramework: Codable, Hashable, Identifiable, Sendable {
    public let id: String
    public let name: String
    public let category: FrameworkCategory
    public let purpose: String
    public let estimatedMinutes: Int
    public let iconName: String
    public let triggerKeywords: [String]
    public let steps: [FrameworkStepTemplate]

    public init(
        id: String,
        name: String,
        category: FrameworkCategory,
        purpose: String,
        estimatedMinutes: Int,
        iconName: String,
        triggerKeywords: [String] = [],
        steps: [FrameworkStepTemplate]
    ) {
        self.id = id
        self.name = name
        self.category = category
        self.purpose = purpose
        self.estimatedMinutes = estimatedMinutes
        self.iconName = iconName
        self.triggerKeywords = triggerKeywords
        self.steps = steps
    }
}

public enum FrameworkPickerFilter: Hashable, Identifiable, Sendable {
    case all
    case pinned
    case recent
    case quick
    case category(FrameworkCategory)

    public static var allCases: [FrameworkPickerFilter] {
        [.all, .pinned, .recent, .quick] + FrameworkCategory.allCases.map { .category($0) }
    }

    public var id: String {
        switch self {
        case .all: return "all"
        case .pinned: return "pinned"
        case .recent: return "recent"
        case .quick: return "quick"
        case .category(let category): return "cat_\(category.rawValue)"
        }
    }

    public var displayName: String {
        switch self {
        case .all: return "All"
        case .pinned: return "Pinned"
        case .recent: return "Recent"
        case .quick: return "≤ 5 min"
        case .category(let category): return category.displayName
        }
    }

    public var systemImage: String {
        switch self {
        case .all: return "square.grid.2x2"
        case .pinned: return "pin.fill"
        case .recent: return "clock.arrow.circlepath"
        case .quick: return "bolt.fill"
        case .category(let category): return category.systemImage
        }
    }
}

public struct FrameworkUsageStats: Hashable, Sendable {
    public let frameworkId: String
    public let completedCount: Int
    public let lastUsedAt: Date?
    public let avgDelta: Double?

    public init(
        frameworkId: String,
        completedCount: Int,
        lastUsedAt: Date?,
        avgDelta: Double?
    ) {
        self.frameworkId = frameworkId
        self.completedCount = completedCount
        self.lastUsedAt = lastUsedAt
        self.avgDelta = avgDelta
    }

    public func formattedDelta(for style: CheckInStyle) -> String? {
        guard completedCount >= 2, let avgDelta else { return nil }
        let absVal = abs(avgDelta)
        let number = absVal.truncatingRemainder(dividingBy: 1) < 0.05
            ? String(format: "%.0f", absVal)
            : String(format: "%.1f", absVal)
        let sign = avgDelta < 0 ? "−" : (avgDelta > 0 ? "+" : "")
        return "Avg \(sign)\(number) \(style.metricName.lowercased())"
    }
}

public struct ResumeSessionCandidate: Identifiable, Hashable, Sendable {
    public var id: String { session.id }
    public let session: ThinkingSession
    public let framework: ThinkingFramework
    public let takeCount: Int

    public var currentStepNumber: Int {
        guard !framework.steps.isEmpty else { return 1 }
        return min(framework.steps.count, max(1, session.currentStepIndex + 1))
    }

    public var totalSteps: Int {
        framework.steps.count
    }

    public init(session: ThinkingSession, framework: ThinkingFramework, takeCount: Int) {
        self.session = session
        self.framework = framework
        self.takeCount = takeCount
    }
}

public enum PinnedFrameworkStore {
    public static let starterIds = [
        "somatic-vocal-reset",
        "cbt-thought-record",
        "evening-brain-dump"
    ]

    private static let idsKey = "marginvoice.pinnedFrameworkIDs.v1"
    private static let customizedKey = "marginvoice.hasCustomizedPinnedFrameworks.v1"

    public static func loadPinnedIds(userDefaults: UserDefaults = .standard) -> [String] {
        if !userDefaults.bool(forKey: customizedKey) {
            return starterIds
        }
        return userDefaults.stringArray(forKey: idsKey) ?? []
    }

    @discardableResult
    public static func togglePin(
        frameworkId: String,
        userDefaults: UserDefaults = .standard
    ) -> [String] {
        var current = loadPinnedIds(userDefaults: userDefaults)
        if let idx = current.firstIndex(of: frameworkId) {
            current.remove(at: idx)
        } else {
            current.append(frameworkId)
        }
        savePinnedIds(current, userDefaults: userDefaults)
        return current
    }

    public static func savePinnedIds(_ ids: [String], userDefaults: UserDefaults = .standard) {
        userDefaults.set(true, forKey: customizedKey)
        userDefaults.set(ids, forKey: idsKey)
    }

    public static func quickAccessFrameworks(
        from all: [ThinkingFramework],
        pinnedIds: [String],
        usageStats: [String: FrameworkUsageStats],
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> [ThinkingFramework] {
        let byId = Dictionary(uniqueKeysWithValues: all.map { ($0.id, $0) })
        var result: [ThinkingFramework] = pinnedIds.compactMap { byId[$0] }

        if result.isEmpty {
            result = all
                .filter { usageStats[$0.id]?.lastUsedAt != nil }
                .sorted {
                    (usageStats[$0.id]?.lastUsedAt ?? .distantPast) > (usageStats[$1.id]?.lastUsedAt ?? .distantPast)
                }
                .prefix(3)
                .map { $0 }
        }

        // Subtle evening nudge: surface Evening Brain Dump after 8 PM if not completed today.
        let hour = calendar.component(.hour, from: now)
        if hour >= 20,
           let evening = byId["evening-brain-dump"],
           !result.contains(where: { $0.id == evening.id }) {
            let completedToday = usageStats[evening.id]?.lastUsedAt.map { calendar.isDate($0, inSameDayAs: now) } ?? false
            if !completedToday && result.count < 4 {
                result.append(evening)
            }
        }

        return result
    }
}

public struct ThinkingSession: Codable, FetchableRecord, PersistableRecord, Identifiable, Hashable, Sendable {
    public static let databaseTableName = "thinking_sessions"

    public var id: String
    public var frameworkId: String
    public var frameworkName: String
    public var category: FrameworkCategory
    public var title: String
    public var currentStepIndex: Int
    public var intensityPre: Int?
    public var intensityPost: Int?
    public var isCompleted: Bool
    public var createdAt: Date
    public var updatedAt: Date
    public var completedAt: Date?

    public var intensityDelta: Int? {
        guard let pre = intensityPre, let post = intensityPost else { return nil }
        return post - pre
    }

    public init(
        id: String = UUID().uuidString,
        frameworkId: String,
        frameworkName: String,
        category: FrameworkCategory,
        title: String,
        currentStepIndex: Int = 0,
        intensityPre: Int? = nil,
        intensityPost: Int? = nil,
        isCompleted: Bool = false,
        createdAt: Date = Date(),
        updatedAt: Date = Date(),
        completedAt: Date? = nil
    ) {
        self.id = id
        self.frameworkId = frameworkId
        self.frameworkName = frameworkName
        self.category = category
        self.title = title
        self.currentStepIndex = currentStepIndex
        self.intensityPre = intensityPre
        self.intensityPost = intensityPost
        self.isCompleted = isCompleted
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.completedAt = completedAt
    }
}

public struct VoiceTake: Codable, FetchableRecord, PersistableRecord, Identifiable, Hashable, Sendable {
    public static let databaseTableName = "voice_takes"

    public var id: String
    public var sessionId: String
    public var stepId: String
    public var stepIndex: Int
    public var stepTitle: String
    public var roleBadge: String
    public var promptQuestion: String?
    public var rawTranscript: String
    public var editedTranscript: String
    public var audioPath: String?
    public var durationSeconds: Double
    public var whisperModel: String?
    public var createdAt: Date
    public var updatedAt: Date

    public var isEdited: Bool {
        editedTranscript != rawTranscript
    }

    public init(
        id: String = UUID().uuidString,
        sessionId: String,
        stepId: String,
        stepIndex: Int,
        stepTitle: String,
        roleBadge: String,
        promptQuestion: String? = nil,
        rawTranscript: String,
        editedTranscript: String? = nil,
        audioPath: String? = nil,
        durationSeconds: Double = 0,
        whisperModel: String? = nil,
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.sessionId = sessionId
        self.stepId = stepId
        self.stepIndex = stepIndex
        self.stepTitle = stepTitle
        self.roleBadge = roleBadge
        self.promptQuestion = promptQuestion
        self.rawTranscript = rawTranscript
        self.editedTranscript = editedTranscript ?? rawTranscript
        self.audioPath = audioPath
        self.durationSeconds = durationSeconds
        self.whisperModel = whisperModel
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}

public struct SessionDetail: Sendable {
    public let session: ThinkingSession
    public let framework: ThinkingFramework
    public let takes: [VoiceTake]

    public init(session: ThinkingSession, framework: ThinkingFramework, takes: [VoiceTake]) {
        self.session = session
        self.framework = framework
        self.takes = takes
    }

    public func takes(forStepId stepId: String) -> [VoiceTake] {
        takes.filter { $0.stepId == stepId }
    }

    public func totalDuration(forStepId stepId: String) -> Double {
        takes.filter { $0.stepId == stepId }.reduce(0) { $0 + $1.durationSeconds }
    }

    public var totalDuration: Double {
        takes.reduce(0) { $0 + $1.durationSeconds }
    }

    public var completedStepIds: Set<String> {
        Set(takes.map(\.stepId))
    }
}

public struct SessionTimelineSummary: Identifiable, Hashable, Sendable {
    public var id: String { session.id }
    public let session: ThinkingSession
    public let takeCount: Int
    public let totalDurationSeconds: Double
    public let takeawayPreview: String?

    public init(
        session: ThinkingSession,
        takeCount: Int,
        totalDurationSeconds: Double,
        takeawayPreview: String?
    ) {
        self.session = session
        self.takeCount = takeCount
        self.totalDurationSeconds = totalDurationSeconds
        self.takeawayPreview = takeawayPreview
    }
}
