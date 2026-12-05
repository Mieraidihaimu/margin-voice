import Foundation
import GRDB

public enum ReadingMode: String, Codable, CaseIterable, Sendable, Identifiable {
    case guidedPacer = "guided_pacer"
    case singleWordORP = "single_word_orp"
    case phraseRSVP = "phrase_rsvp"
    case skimSprint = "skim_sprint"
    case baselineFreeRead = "baseline_free_read"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .guidedPacer: return "Guided Pacer"
        case .singleWordORP: return "1-Word ORP"
        case .phraseRSVP: return "Phrase RSVP"
        case .skimSprint: return "Skim & Scan"
        case .baselineFreeRead: return "Baseline Read"
        }
    }

    public var shortLabel: String {
        switch self {
        case .guidedPacer: return "Pacer"
        case .singleWordORP: return "1-Word"
        case .phraseRSVP: return "Phrase"
        case .skimSprint: return "Skim"
        case .baselineFreeRead: return "Baseline"
        }
    }

    public var subtitle: String {
        switch self {
        case .guidedPacer:
            return "Sweeping phrase highlight over full paragraphs to cut regressions"
        case .singleWordORP:
            return "One word at a time with a single highlighted focal letter locked at center"
        case .phraseRSVP:
            return "2–4 word syntactic chunks at a fixed focal point to suppress inner speech"
        case .skimSprint:
            return "Time-boxed pass emphasizing headings, topic sentences, and conclusions"
        case .baselineFreeRead:
            return "Unpaced stopwatch read to measure natural WPM and calibrate targets"
        }
    }

    public var systemImage: String {
        switch self {
        case .guidedPacer: return "text.line.first.and.arrowtriangle.forward"
        case .singleWordORP: return "scope"
        case .phraseRSVP: return "viewfinder"
        case .skimSprint: return "bolt.horizontal"
        case .baselineFreeRead: return "stopwatch"
        }
    }

    public var defaultTargetWPM: Int {
        switch self {
        case .guidedPacer: return 280
        case .singleWordORP: return 360
        case .phraseRSVP: return 320
        case .skimSprint: return 450
        case .baselineFreeRead: return 240
        }
    }

    public var defaultChunkSize: Int {
        switch self {
        case .guidedPacer: return 3
        case .singleWordORP: return 1
        case .phraseRSVP: return 2
        case .skimSprint: return 4
        case .baselineFreeRead: return 3
        }
    }

    public var locksSingleWord: Bool {
        self == .singleWordORP
    }

    public var usesRSVPStage: Bool {
        self == .singleWordORP || self == .phraseRSVP
    }

    public var usesAdaptiveSpeed: Bool {
        self != .baselineFreeRead
    }
}

public enum ChunkingStrategy: String, Codable, CaseIterable, Sendable, Identifiable {
    case semantic
    case fixed

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .semantic: return "Semantic"
        case .fixed: return "Fixed"
        }
    }

    public var subtitle: String {
        switch self {
        case .semantic: return "Groups noun, verb, and prepositional phrases naturally"
        case .fixed: return "Splits strictly every N words"
        }
    }
}

public enum PassageSource: String, Codable, Sendable {
    case builtIn
    case importedDocument
    case clipboard

    public var displayName: String {
        switch self {
        case .builtIn: return "Built-In"
        case .importedDocument: return "Imported"
        case .clipboard: return "Pasted"
        }
    }
}

public enum QuestionKind: String, Codable, Sendable {
    case mainIdea = "main_idea"
    case detail
    case inference
    case trueFalseNotGiven = "tfng"

    public var label: String {
        switch self {
        case .mainIdea: return "Main Idea"
        case .detail: return "Detail"
        case .inference: return "Inference"
        case .trueFalseNotGiven: return "T / F / NG"
        }
    }
}

public struct ComprehensionQuestion: Identifiable, Codable, Hashable, Sendable {
    public let id: String
    public let prompt: String
    public let options: [String]
    public let correctIndex: Int
    public let kind: QuestionKind
    public let explanation: String
    public let anchorBlockKey: String?

    public init(
        id: String,
        prompt: String,
        options: [String],
        correctIndex: Int,
        kind: QuestionKind,
        explanation: String,
        anchorBlockKey: String? = nil
    ) {
        self.id = id
        self.prompt = prompt
        self.options = options
        self.correctIndex = correctIndex
        self.kind = kind
        self.explanation = explanation
        self.anchorBlockKey = anchorBlockKey
    }
}

public struct TextChunk: Identifiable, Hashable, Sendable {
    public let id: Int
    public let text: String
    public let wordCount: Int
    public let pauseMultiplier: Double
    public let orpIndex: Int
    public let blockID: String
    public let sentenceIndex: Int
    public let isVisualBlockPause: Bool
    public let isSkimAnchor: Bool

    public init(
        id: Int,
        text: String,
        wordCount: Int,
        pauseMultiplier: Double,
        orpIndex: Int,
        blockID: String,
        sentenceIndex: Int,
        isVisualBlockPause: Bool = false,
        isSkimAnchor: Bool = false
    ) {
        self.id = id
        self.text = text
        self.wordCount = wordCount
        self.pauseMultiplier = pauseMultiplier
        self.orpIndex = orpIndex
        self.blockID = blockID
        self.sentenceIndex = sentenceIndex
        self.isVisualBlockPause = isVisualBlockPause
        self.isSkimAnchor = isSkimAnchor
    }
}

public struct ReadingPassage: Identifiable, Codable, Hashable, Sendable {
    public let id: String
    public let title: String
    public let source: PassageSource
    public let difficulty: Int
    public let wordCount: Int
    public let bodyMarkdown: String
    public let expectedConcepts: [String]
    public let questions: [ComprehensionQuestion]
    public let category: String
    public let createdAt: Date

    public init(
        id: String,
        title: String,
        source: PassageSource,
        difficulty: Int,
        wordCount: Int,
        bodyMarkdown: String,
        expectedConcepts: [String],
        questions: [ComprehensionQuestion] = [],
        category: String = "General",
        createdAt: Date = Date()
    ) {
        self.id = id
        self.title = title
        self.source = source
        self.difficulty = min(5, max(1, difficulty))
        self.wordCount = wordCount
        self.bodyMarkdown = bodyMarkdown
        self.expectedConcepts = expectedConcepts
        self.questions = questions
        self.category = category
        self.createdAt = createdAt
    }

    public var estimatedMinutesAt250WPM: Double {
        max(0.5, Double(wordCount) / 250.0)
    }
}

public struct ReadingPassageRecord: Codable, FetchableRecord, PersistableRecord, Identifiable, Hashable, Sendable {
    public static let databaseTableName = "reading_passage"

    public var id: String
    public var title: String
    public var source: PassageSource
    public var difficulty: Int
    public var wordCount: Int
    public var bodyMarkdown: String
    public var expectedConceptsJson: String
    public var createdAt: Date

    enum CodingKeys: String, CodingKey {
        case id
        case title
        case source
        case difficulty
        case wordCount = "word_count"
        case bodyMarkdown = "body_markdown"
        case expectedConceptsJson = "expected_concepts_json"
        case createdAt = "created_at"
    }

    public init(
        id: String,
        title: String,
        source: PassageSource,
        difficulty: Int,
        wordCount: Int,
        bodyMarkdown: String,
        expectedConceptsJson: String,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.title = title
        self.source = source
        self.difficulty = difficulty
        self.wordCount = wordCount
        self.bodyMarkdown = bodyMarkdown
        self.expectedConceptsJson = expectedConceptsJson
        self.createdAt = createdAt
    }

    public init(passage: ReadingPassage) {
        self.id = passage.id
        self.title = passage.title
        self.source = passage.source
        self.difficulty = passage.difficulty
        self.wordCount = passage.wordCount
        self.bodyMarkdown = passage.bodyMarkdown
        self.expectedConceptsJson = Self.encodeConcepts(passage.expectedConcepts)
        self.createdAt = passage.createdAt
    }

    public var expectedConcepts: [String] {
        Self.decodeConcepts(expectedConceptsJson)
    }

    public func toPassage(questions: [ComprehensionQuestion] = [], category: String = "Imported") -> ReadingPassage {
        ReadingPassage(
            id: id,
            title: title,
            source: source,
            difficulty: difficulty,
            wordCount: wordCount,
            bodyMarkdown: bodyMarkdown,
            expectedConcepts: expectedConcepts,
            questions: questions,
            category: category,
            createdAt: createdAt
        )
    }

    public static func encodeConcepts(_ concepts: [String]) -> String {
        let encoder = JSONEncoder()
        guard let data = try? encoder.encode(concepts),
              let str = String(data: data, encoding: .utf8) else {
            return "[]"
        }
        return str
    }

    public static func decodeConcepts(_ json: String) -> [String] {
        guard let data = json.data(using: .utf8),
              let decoded = try? JSONDecoder().decode([String].self, from: data) else {
            return []
        }
        return decoded
    }
}

public enum SelfAuditCriterion: String, CaseIterable, Codable, Sendable, Identifiable {
    case coreThesis = "core_thesis"
    case keyEvidence = "key_evidence"
    case nuanceConclusion = "nuance_conclusion"

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .coreThesis: return "Core Thesis"
        case .keyEvidence: return "Key Evidence"
        case .nuanceConclusion: return "Nuance & Conclusion"
        }
    }

    public var prompt: String {
        switch self {
        case .coreThesis: return "Did you capture the author's primary claim accurately?"
        case .keyEvidence: return "Did you recall the main supporting mechanisms or examples?"
        case .nuanceConclusion: return "Did you retain the caveats, limits, or final takeaway?"
        }
    }
}

public enum SelfAuditRating: Double, Codable, CaseIterable, Sendable, Identifiable {
    case miss = 0.0
    case partial = 0.5
    case pass = 1.0

    public var id: Double { rawValue }

    public var label: String {
        switch self {
        case .miss: return "Miss"
        case .partial: return "Partial"
        case .pass: return "Pass"
        }
    }
}

public struct ReadingAttempt: Identifiable, Codable, FetchableRecord, PersistableRecord, Hashable, Sendable {
    public static let databaseTableName = "reading_attempt"

    public var id: String
    public var passageID: String
    public var mode: ReadingMode
    public var targetWPM: Int
    public var rawWPM: Double
    public var comprehensionScore: Double
    public var effectiveWPM: Double
    public var chunkSize: Int
    public var readingDurationSec: Double
    public var oralTranscript: String?
    public var matchedConceptsJSON: String?
    public var createdAt: Date

    enum CodingKeys: String, CodingKey {
        case id
        case passageID = "passage_id"
        case mode
        case targetWPM = "target_wpm"
        case rawWPM = "raw_wpm"
        case comprehensionScore = "comprehension_score"
        case effectiveWPM = "effective_wpm"
        case chunkSize = "chunk_size"
        case readingDurationSec = "reading_duration_sec"
        case oralTranscript = "oral_transcript"
        case matchedConceptsJSON = "matched_concepts_json"
        case createdAt = "created_at"
    }

    public init(
        id: String = UUID().uuidString,
        passageID: String,
        mode: ReadingMode,
        targetWPM: Int,
        rawWPM: Double,
        comprehensionScore: Double,
        effectiveWPM: Double,
        chunkSize: Int,
        readingDurationSec: Double,
        oralTranscript: String? = nil,
        matchedConceptsJSON: String? = nil,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.passageID = passageID
        self.mode = mode
        self.targetWPM = targetWPM
        self.rawWPM = rawWPM
        self.comprehensionScore = comprehensionScore
        self.effectiveWPM = effectiveWPM
        self.chunkSize = chunkSize
        self.readingDurationSec = readingDurationSec
        self.oralTranscript = oralTranscript
        self.matchedConceptsJSON = matchedConceptsJSON
        self.createdAt = createdAt
    }

    public var matchedConcepts: [String] {
        guard let matchedConceptsJSON,
              let data = matchedConceptsJSON.data(using: .utf8),
              let decoded = try? JSONDecoder().decode([String].self, from: data) else {
            return []
        }
        return decoded
    }
}

public struct ReadingProfile: Codable, FetchableRecord, PersistableRecord, Hashable, Sendable {
    public static let databaseTableName = "reading_profile"

    public var mode: ReadingMode
    public var currentTargetWPM: Int
    public var baselineWPM: Double?
    public var consecutivePassStreak: Int
    public var preferredChunkSize: Int
    public var updatedAt: Date

    enum CodingKeys: String, CodingKey {
        case mode
        case currentTargetWPM = "current_target_wpm"
        case baselineWPM = "baseline_wpm"
        case consecutivePassStreak = "consecutive_pass_streak"
        case preferredChunkSize = "preferred_chunk_size"
        case updatedAt = "updated_at"
    }

    public init(
        mode: ReadingMode,
        currentTargetWPM: Int? = nil,
        baselineWPM: Double? = nil,
        consecutivePassStreak: Int = 0,
        preferredChunkSize: Int? = nil,
        updatedAt: Date = Date()
    ) {
        self.mode = mode
        self.currentTargetWPM = currentTargetWPM ?? mode.defaultTargetWPM
        self.baselineWPM = baselineWPM
        self.consecutivePassStreak = consecutivePassStreak
        self.preferredChunkSize = preferredChunkSize ?? mode.defaultChunkSize
        self.updatedAt = updatedAt
    }
}

public enum ReadingAdaptiveAdjustment: Equatable, Sendable {
    case increased(newWPM: Int, delta: Int)
    case held(wpm: Int, streak: Int)
    case decreased(newWPM: Int, delta: Int, suggestSmallerChunk: Bool)
    case baselineRecorded(wpm: Int)

    public var badgeText: String {
        switch self {
        case .increased(let newWPM, let delta):
            return "Target +\(delta) → \(newWPM) WPM"
        case .held(let wpm, let streak):
            if streak > 0 {
                return "Holding \(wpm) WPM (streak \(streak)/2)"
            }
            return "Holding \(wpm) WPM to consolidate"
        case .decreased(let newWPM, let delta, let suggestSmallerChunk):
            let base = "Target \(delta) → \(newWPM) WPM"
            return suggestSmallerChunk ? "\(base) · Try smaller chunks" : base
        case .baselineRecorded(let wpm):
            return "Baseline calibrated: \(wpm) WPM"
        }
    }
}

public struct ReadingTrendPoint: Identifiable, Hashable, Sendable {
    public let id: String
    public let index: Int
    public let date: Date
    public let mode: ReadingMode
    public let rawWPM: Double
    public let effectiveWPM: Double
    public let comprehensionScore: Double

    public init(
        id: String,
        index: Int,
        date: Date,
        mode: ReadingMode,
        rawWPM: Double,
        effectiveWPM: Double,
        comprehensionScore: Double
    ) {
        self.id = id
        self.index = index
        self.date = date
        self.mode = mode
        self.rawWPM = rawWPM
        self.effectiveWPM = effectiveWPM
        self.comprehensionScore = comprehensionScore
    }
}

public struct ReadingOverview: Sendable {
    public let profilesByMode: [ReadingMode: ReadingProfile]
    public let recentAttempts: [ReadingAttempt]
    public let importedPassages: [ReadingPassage]
    public let bestEffectiveWPM: Double
    public let averageComprehension: Double
    public let totalDrills: Int
    public let trendPoints: [ReadingTrendPoint]

    public init(
        profilesByMode: [ReadingMode: ReadingProfile],
        recentAttempts: [ReadingAttempt],
        importedPassages: [ReadingPassage],
        bestEffectiveWPM: Double,
        averageComprehension: Double,
        totalDrills: Int,
        trendPoints: [ReadingTrendPoint]
    ) {
        self.profilesByMode = profilesByMode
        self.recentAttempts = recentAttempts
        self.importedPassages = importedPassages
        self.bestEffectiveWPM = bestEffectiveWPM
        self.averageComprehension = averageComprehension
        self.totalDrills = totalDrills
        self.trendPoints = trendPoints
    }
}

public struct PassageChapter: Identifiable, Hashable, Sendable {
    public let id: String
    public let index: Int
    public let title: String
    public let bodyMarkdown: String
    public let wordCount: Int
    public let expectedConcepts: [String]
}
