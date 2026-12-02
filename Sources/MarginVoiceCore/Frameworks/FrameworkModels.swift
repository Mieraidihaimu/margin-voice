import Foundation
import GRDB

public enum CheckInStyle: String, Codable, Sendable {
    case intensity
    case clarity

    public var metricName: String {
        switch self {
        case .intensity: return "Intensity"
        case .clarity: return "Clarity"
        }
    }

    public var lowAnchor: String {
        switch self {
        case .intensity: return "Calm"
        case .clarity: return "Foggy hunch"
        }
    }

    public var midAnchor: String {
        switch self {
        case .intensity: return "Moderate"
        case .clarity: return "Taking shape"
        }
    }

    public var highAnchor: String {
        switch self {
        case .intensity: return "Intense"
        case .clarity: return "Crisp & actionable"
        }
    }

    public var exportShiftLabel: String {
        switch self {
        case .intensity: return "Emotional Shift"
        case .clarity: return "Clarity Shift"
        }
    }

    public var exportInitialLabel: String {
        switch self {
        case .intensity: return "Initial Intensity"
        case .clarity: return "Initial Clarity"
        }
    }

    public var exportTakeawayLabel: String {
        switch self {
        case .intensity: return "Takeaway"
        case .clarity: return "Core Thesis & Next Move"
        }
    }

    public func isPositiveShift(pre: Int, post: Int) -> Bool {
        switch self {
        case .intensity: return post < pre
        case .clarity: return post > pre
        }
    }

    public func isSignificantShift(delta: Int) -> Bool {
        switch self {
        case .intensity: return delta <= -2
        case .clarity: return delta >= 2
        }
    }

    public func defaultPostRating(fromPre pre: Int?) -> Int {
        guard let pre else {
            return self == .clarity ? 7 : 4
        }
        switch self {
        case .intensity: return max(1, pre - 2)
        case .clarity: return min(10, pre + 2)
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

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .worryManagement: return "Worry Management"
        case .stressReset: return "Stress Reset"
        case .emotionalDiscovery: return "Emotional Discovery"
        case .structuredThinking: return "Structured Thinking"
        case .ideaExploration: return "Idea Exploration"
        case .dailyClarity: return "Daily Clarity"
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
        }
    }

    public var checkInStyle: CheckInStyle {
        switch self {
        case .ideaExploration: return .clarity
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
    public let steps: [FrameworkStepTemplate]

    public init(
        id: String,
        name: String,
        category: FrameworkCategory,
        purpose: String,
        estimatedMinutes: Int,
        iconName: String,
        steps: [FrameworkStepTemplate]
    ) {
        self.id = id
        self.name = name
        self.category = category
        self.purpose = purpose
        self.estimatedMinutes = estimatedMinutes
        self.iconName = iconName
        self.steps = steps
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
