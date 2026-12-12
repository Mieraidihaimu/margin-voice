import Foundation
import GRDB

public enum WritingPillar: String, Codable, CaseIterable, Sendable, Identifiable {
    case biteSizeWriting = "bite_size_writing"
    case outlinesAndStructure = "outlines_and_structure"
    case clarityPersuasion = "clarity_persuasion"
    case impromptuArgument = "impromptu_argument"
    case storytelling = "storytelling"
    case technicalCrisp = "technical_crisp"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .biteSizeWriting: return "Bite-Size Writing"
        case .outlinesAndStructure: return "Outlines & Structure"
        case .clarityPersuasion: return "Clarity & Persuasion"
        case .impromptuArgument: return "Impromptu & Argument"
        case .storytelling: return "Storytelling"
        case .technicalCrisp: return "Technical & Crisp Messaging"
        }
    }

    public var subtitle: String {
        switch self {
        case .biteSizeWriting: return "Sharpen a sentence or build a paragraph"
        case .outlinesAndStructure: return "Plan a whole piece or reorganize a draft"
        case .clarityPersuasion: return "Lead with the answer and earn buy-in quickly"
        case .impromptuArgument: return "Structure thoughts live without trailing off"
        case .storytelling: return "Anchor abstract claims in concrete scenes"
        case .technicalCrisp: return "Make trade-offs and openings impossible to miss"
        }
    }

    public var systemImage: String {
        switch self {
        case .biteSizeWriting: return "pencil.line"
        case .outlinesAndStructure: return "list.bullet.indent"
        case .clarityPersuasion: return "arrow.up.right.circle"
        case .impromptuArgument: return "waveform.and.mic"
        case .storytelling: return "book.pages"
        case .technicalCrisp: return "slider.horizontal.3"
        }
    }
}

public struct WritingSegment: Codable, Hashable, Identifiable, Sendable {
    public let id: String
    public let role: String
    public let text: String

    public init(id: String = UUID().uuidString, role: String, text: String) {
        self.id = id
        self.role = role
        self.text = text
    }
}

public struct RubricItem: Codable, Hashable, Identifiable, Sendable {
    public let id: String
    public let question: String

    public init(id: String, question: String) {
        self.id = id
        self.question = question
    }
}

public struct WritingDrill: Codable, Hashable, Identifiable, Sendable {
    public let id: String
    public let biteId: String
    public let title: String
    public let prompt: String
    public let audience: String
    public let targetSeconds: Int
    public let minSentences: Int
    public let maxSentences: Int
    public let starterCue: String?

    public var sentenceTarget: String {
        if minSentences == maxSentences {
            return minSentences == 1 ? "1 sentence" : "\(minSentences) sentences"
        }
        return "\(minSentences)–\(maxSentences) sentences"
    }

    public init(
        id: String,
        biteId: String,
        title: String,
        prompt: String,
        audience: String,
        targetSeconds: Int = 60,
        minSentences: Int = 3,
        maxSentences: Int = 4,
        starterCue: String? = nil
    ) {
        self.id = id
        self.biteId = biteId
        self.title = title
        self.prompt = prompt
        self.audience = audience
        self.targetSeconds = targetSeconds
        self.minSentences = minSentences
        self.maxSentences = maxSentences
        self.starterCue = starterCue
    }
}

public struct WritingBite: Codable, Hashable, Identifiable, Sendable {
    public let id: String
    public let slug: String
    public let title: String
    public let pillar: WritingPillar
    public let mentalModel: String
    public let whenToUse: String
    public let antiPattern: String
    public let beforeExample: String
    public let afterSegments: [WritingSegment]
    public let rubricCriteria: [RubricItem]
    public let drills: [WritingDrill]
    public let iconName: String

    public init(
        id: String,
        slug: String,
        title: String,
        pillar: WritingPillar,
        mentalModel: String,
        whenToUse: String,
        antiPattern: String,
        beforeExample: String,
        afterSegments: [WritingSegment],
        rubricCriteria: [RubricItem],
        drills: [WritingDrill],
        iconName: String
    ) {
        self.id = id
        self.slug = slug
        self.title = title
        self.pillar = pillar
        self.mentalModel = mentalModel
        self.whenToUse = whenToUse
        self.antiPattern = antiPattern
        self.beforeExample = beforeExample
        self.afterSegments = afterSegments
        self.rubricCriteria = rubricCriteria
        self.drills = drills
        self.iconName = iconName
    }
}

public enum WritingInputMode: String, Codable, CaseIterable, Sendable {
    case voice
    case text

    public var displayName: String {
        switch self {
        case .voice: return "Voice"
        case .text: return "Write"
        }
    }
}

public enum WritingConfidence: Int, Codable, CaseIterable, Sendable, Identifiable {
    case fumbled = 1
    case gotIt = 2
    case automatic = 3

    public var id: Int { rawValue }

    public var title: String {
        switch self {
        case .fumbled: return "Fumbled"
        case .gotIt: return "Got it"
        case .automatic: return "Automatic"
        }
    }

    public var hint: String {
        switch self {
        case .fumbled: return "Reset · Review tomorrow"
        case .gotIt: return "Advance +1 tier"
        case .automatic: return "Advance +2 tiers"
        }
    }
}

public struct WritingAttempt: Codable, FetchableRecord, PersistableRecord, Identifiable, Hashable, Sendable {
    public static let databaseTableName = "writing_attempt"

    public var id: String
    public var biteId: String
    public var drillId: String
    public var inputMode: WritingInputMode
    public var transcript: String
    public var audioFilename: String?
    public var durationSeconds: Double
    public var rubricResultsJson: String
    public var rubricScore: Double
    public var confidence: WritingConfidence
    public var reflectionNote: String?
    public var createdAt: Date

    enum CodingKeys: String, CodingKey {
        case id
        case biteId = "bite_id"
        case drillId = "drill_id"
        case inputMode = "input_mode"
        case transcript
        case audioFilename = "audio_filename"
        case durationSeconds = "duration_seconds"
        case rubricResultsJson = "rubric_results_json"
        case rubricScore = "rubric_score"
        case confidence
        case reflectionNote = "reflection_note"
        case createdAt = "created_at"
    }

    public init(
        id: String = UUID().uuidString,
        biteId: String,
        drillId: String,
        inputMode: WritingInputMode,
        transcript: String,
        audioFilename: String? = nil,
        durationSeconds: Double,
        rubricResultsJson: String,
        rubricScore: Double,
        confidence: WritingConfidence,
        reflectionNote: String? = nil,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.biteId = biteId
        self.drillId = drillId
        self.inputMode = inputMode
        self.transcript = transcript
        self.audioFilename = audioFilename
        self.durationSeconds = durationSeconds
        self.rubricResultsJson = rubricResultsJson
        self.rubricScore = rubricScore
        self.confidence = confidence
        self.reflectionNote = reflectionNote
        self.createdAt = createdAt
    }

    public var rubricResults: [String: Bool] {
        guard let data = rubricResultsJson.data(using: .utf8),
              let decoded = try? JSONDecoder().decode([String: Bool].self, from: data) else {
            return [:]
        }
        return decoded
    }

    public static func encodeRubricResults(_ results: [String: Bool]) -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        guard let data = try? encoder.encode(results),
              let string = String(data: data, encoding: .utf8) else {
            return "{}"
        }
        return string
    }
}

public struct WritingMastery: Codable, FetchableRecord, PersistableRecord, Identifiable, Hashable, Sendable {
    public static let databaseTableName = "writing_mastery"

    public var biteId: String
    public var attemptsCount: Int
    public var leitnerBox: Int
    public var lastRubricScore: Double
    public var lastPracticedAt: Date?
    public var nextReviewAt: Date?

    public var id: String { biteId }

    enum CodingKeys: String, CodingKey {
        case biteId = "bite_id"
        case attemptsCount = "attempts_count"
        case leitnerBox = "leitner_box"
        case lastRubricScore = "last_rubric_score"
        case lastPracticedAt = "last_practiced_at"
        case nextReviewAt = "next_review_at"
    }

    public init(
        biteId: String,
        attemptsCount: Int = 0,
        leitnerBox: Int = 0,
        lastRubricScore: Double = 0,
        lastPracticedAt: Date? = nil,
        nextReviewAt: Date? = nil
    ) {
        self.biteId = biteId
        self.attemptsCount = attemptsCount
        self.leitnerBox = leitnerBox
        self.lastRubricScore = lastRubricScore
        self.lastPracticedAt = lastPracticedAt
        self.nextReviewAt = nextReviewAt
    }

    public var isSharp: Bool {
        attemptsCount > 0 && leitnerBox >= 2
    }

    public func isDue(at date: Date = Date()) -> Bool {
        guard let nextReviewAt else { return false }
        return nextReviewAt <= date
    }

    public var tierLabel: String {
        if attemptsCount == 0 {
            return "New"
        }
        switch leitnerBox {
        case 0: return "Warm-Up"
        case 1: return "Building"
        case 2, 3: return "Sharp"
        default: return "Automatic"
        }
    }
}

public enum WritingUpNextReason: Equatable, Sendable {
    case dueReview
    case unstarted
    case upcomingReview

    public var badgeText: String {
        switch self {
        case .dueReview: return "Due for Review"
        case .unstarted: return "New Framework"
        case .upcomingReview: return "Keep Sharp"
        }
    }
}

public struct WritingUpNextItem: Identifiable, Hashable, Sendable {
    public let bite: WritingBite
    public let mastery: WritingMastery?
    public let reason: WritingUpNextReason
    public let recommendedDrill: WritingDrill

    public var id: String { bite.id }

    public init(
        bite: WritingBite,
        mastery: WritingMastery?,
        reason: WritingUpNextReason,
        recommendedDrill: WritingDrill
    ) {
        self.bite = bite
        self.mastery = mastery
        self.reason = reason
        self.recommendedDrill = recommendedDrill
    }
}

public struct WritingTrendPoint: Identifiable, Hashable, Sendable {
    public let id: String
    public let index: Int
    public let biteTitle: String
    public let rubricScore: Double
    public let createdAt: Date

    public init(id: String, index: Int, biteTitle: String, rubricScore: Double, createdAt: Date) {
        self.id = id
        self.index = index
        self.biteTitle = biteTitle
        self.rubricScore = rubricScore
        self.createdAt = createdAt
    }
}

public struct WritingPracticeOverview: Sendable {
    public let totalBites: Int
    public let sharpCount: Int
    public let dueCount: Int
    public let totalAttempts: Int
    public let averageRubricScore: Double
    public let upNext: WritingUpNextItem?
    public let masteryByBiteId: [String: WritingMastery]
    public let recentAttempts: [WritingAttempt]
    public let trendPoints: [WritingTrendPoint]

    public init(
        totalBites: Int,
        sharpCount: Int,
        dueCount: Int,
        totalAttempts: Int,
        averageRubricScore: Double,
        upNext: WritingUpNextItem?,
        masteryByBiteId: [String: WritingMastery],
        recentAttempts: [WritingAttempt],
        trendPoints: [WritingTrendPoint]
    ) {
        self.totalBites = totalBites
        self.sharpCount = sharpCount
        self.dueCount = dueCount
        self.totalAttempts = totalAttempts
        self.averageRubricScore = averageRubricScore
        self.upNext = upNext
        self.masteryByBiteId = masteryByBiteId
        self.recentAttempts = recentAttempts
        self.trendPoints = trendPoints
    }
}
