import Foundation
import GRDB

public enum SessionStoreError: Error, LocalizedError {
    case sessionNotFound(String)
    case takeNotFound(String)
    case unknownFramework(String)

    public var errorDescription: String? {
        switch self {
        case .sessionNotFound(let id):
            return "Thinking session not found: \(id)"
        case .takeNotFound(let id):
            return "Voice take not found: \(id)"
        case .unknownFramework(let id):
            return "Unknown thinking framework: \(id)"
        }
    }
}

public final class SessionStore: Sendable {
    private let dbQueue: DatabaseQueue

    public init(databaseManager: DatabaseManager) {
        self.dbQueue = databaseManager.dbQueue
    }

    public func createSession(
        framework: ThinkingFramework,
        title: String? = nil,
        intensityPre: Int? = nil
    ) throws -> ThinkingSession {
        let now = Date()
        let resolvedTitle: String
        if let title = title?.trimmingCharacters(in: .whitespacesAndNewlines), !title.isEmpty {
            resolvedTitle = title
        } else {
            let fmt = DateFormatter()
            fmt.dateStyle = .medium
            fmt.timeStyle = .short
            resolvedTitle = "\(framework.name) · \(fmt.string(from: now))"
        }

        let session = ThinkingSession(
            frameworkId: framework.id,
            frameworkName: framework.name,
            category: framework.category,
            title: resolvedTitle,
            currentStepIndex: 0,
            intensityPre: intensityPre,
            intensityPost: nil,
            isCompleted: false,
            createdAt: now,
            updatedAt: now,
            completedAt: nil
        )
        try dbQueue.write { db in
            try session.insert(db)
        }
        return session
    }

    public func fetchSessions(
        category: FrameworkCategory? = nil,
        frameworkId: String? = nil
    ) throws -> [ThinkingSession] {
        try dbQueue.read { db in
            var query = ThinkingSession.order(Column("createdAt").desc)
            if let category {
                query = query.filter(Column("category") == category.rawValue)
            }
            if let frameworkId {
                query = query.filter(Column("frameworkId") == frameworkId)
            }
            return try query.fetchAll(db)
        }
    }

    public func fetchSessionDetail(sessionId: String) throws -> SessionDetail {
        try dbQueue.read { db in
            guard let session = try ThinkingSession.fetchOne(db, key: sessionId) else {
                throw SessionStoreError.sessionNotFound(sessionId)
            }
            guard let framework = FrameworkCatalog.framework(withId: session.frameworkId) else {
                throw SessionStoreError.unknownFramework(session.frameworkId)
            }
            let takes = try VoiceTake
                .filter(Column("sessionId") == sessionId)
                .order(Column("stepIndex").asc, Column("createdAt").asc)
                .fetchAll(db)
            return SessionDetail(session: session, framework: framework, takes: takes)
        }
    }

    public func updateCurrentStep(sessionId: String, stepIndex: Int) throws -> ThinkingSession {
        try dbQueue.write { db in
            guard var session = try ThinkingSession.fetchOne(db, key: sessionId) else {
                throw SessionStoreError.sessionNotFound(sessionId)
            }
            session.currentStepIndex = max(0, stepIndex)
            session.updatedAt = Date()
            try session.update(db)
            return session
        }
    }

    public func updateSessionTitle(sessionId: String, title: String) throws -> ThinkingSession {
        try dbQueue.write { db in
            guard var session = try ThinkingSession.fetchOne(db, key: sessionId) else {
                throw SessionStoreError.sessionNotFound(sessionId)
            }
            let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty {
                session.title = trimmed
            }
            session.updatedAt = Date()
            try session.update(db)
            return session
        }
    }

    public func updateIntensity(sessionId: String, pre: Int?, post: Int?) throws -> ThinkingSession {
        try dbQueue.write { db in
            guard var session = try ThinkingSession.fetchOne(db, key: sessionId) else {
                throw SessionStoreError.sessionNotFound(sessionId)
            }
            if let pre {
                session.intensityPre = min(10, max(1, pre))
            }
            if let post {
                session.intensityPost = min(10, max(1, post))
            }
            session.updatedAt = Date()
            try session.update(db)
            return session
        }
    }

    public func completeSession(sessionId: String, intensityPost: Int? = nil) throws -> ThinkingSession {
        try dbQueue.write { db in
            guard var session = try ThinkingSession.fetchOne(db, key: sessionId) else {
                throw SessionStoreError.sessionNotFound(sessionId)
            }
            let now = Date()
            session.isCompleted = true
            session.completedAt = now
            if let intensityPost {
                session.intensityPost = min(10, max(1, intensityPost))
            }
            session.updatedAt = now
            try session.update(db)
            return session
        }
    }

    public func reopenSession(sessionId: String) throws -> ThinkingSession {
        try dbQueue.write { db in
            guard var session = try ThinkingSession.fetchOne(db, key: sessionId) else {
                throw SessionStoreError.sessionNotFound(sessionId)
            }
            session.isCompleted = false
            session.completedAt = nil
            session.updatedAt = Date()
            try session.update(db)
            return session
        }
    }

    public func deleteSession(sessionId: String) throws {
        try dbQueue.write { db in
            _ = try ThinkingSession.deleteOne(db, key: sessionId)
        }
    }

    @discardableResult
    public func deleteSessionIfEmpty(sessionId: String) throws -> Bool {
        try dbQueue.write { db in
            let takeCount = try VoiceTake
                .filter(Column("sessionId") == sessionId)
                .fetchCount(db)
            guard takeCount == 0 else { return false }
            return try ThinkingSession.deleteOne(db, key: sessionId)
        }
    }

    public func addVoiceTake(
        sessionId: String,
        step: FrameworkStepTemplate,
        promptQuestion: String? = nil,
        transcript: String,
        audioPath: String? = nil,
        durationSeconds: Double = 0,
        whisperModel: String? = nil
    ) throws -> VoiceTake {
        let trimmed = transcript.trimmingCharacters(in: .whitespacesAndNewlines)
        return try dbQueue.write { db in
            guard var session = try ThinkingSession.fetchOne(db, key: sessionId) else {
                throw SessionStoreError.sessionNotFound(sessionId)
            }
            let now = Date()
            let take = VoiceTake(
                sessionId: sessionId,
                stepId: step.id,
                stepIndex: step.stepNumber - 1,
                stepTitle: step.title,
                roleBadge: step.roleBadge,
                promptQuestion: promptQuestion,
                rawTranscript: trimmed,
                editedTranscript: trimmed,
                audioPath: audioPath,
                durationSeconds: durationSeconds,
                whisperModel: whisperModel,
                createdAt: now,
                updatedAt: now
            )
            try take.insert(db)

            if step.stepNumber == 1,
               session.category == .ideaExploration,
               session.title.hasPrefix("\(session.frameworkName) · "),
               let autoTitle = Self.workingSeedTitle(from: trimmed) {
                session.title = autoTitle
            }

            session.updatedAt = now
            try session.update(db)
            return take
        }
    }

    private static func workingSeedTitle(from transcript: String) -> String? {
        let normalized = transcript
            .components(separatedBy: .whitespacesAndNewlines)
            .filter { !$0.isEmpty }
            .joined(separator: " ")
        guard !normalized.isEmpty else { return nil }

        let firstSentence = normalized
            .split(whereSeparator: { $0 == "." || $0 == "!" || $0 == "?" || $0 == "\n" })
            .first
            .map(String.init)?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? normalized

        let maxLength = 56
        if firstSentence.count <= maxLength {
            return firstSentence
        }
        let cutoff = firstSentence.prefix(maxLength)
        if let lastSpace = cutoff.lastIndex(of: " ") {
            return String(cutoff[..<lastSpace]).trimmingCharacters(in: .punctuationCharacters) + "…"
        }
        return String(cutoff).trimmingCharacters(in: .punctuationCharacters) + "…"
    }

    public func updateVoiceTakeTranscript(takeId: String, editedTranscript: String) throws -> VoiceTake {
        try dbQueue.write { db in
            guard var take = try VoiceTake.fetchOne(db, key: takeId) else {
                throw SessionStoreError.takeNotFound(takeId)
            }
            take.editedTranscript = editedTranscript.trimmingCharacters(in: .whitespacesAndNewlines)
            take.updatedAt = Date()
            try take.update(db)
            return take
        }
    }

    public func deleteVoiceTake(takeId: String) throws {
        try dbQueue.write { db in
            _ = try VoiceTake.deleteOne(db, key: takeId)
        }
    }

    public func fetchTimelineSummaries(
        category: FrameworkCategory? = nil,
        includeEmpty: Bool = false
    ) throws -> [SessionTimelineSummary] {
        try dbQueue.read { db in
            var query = ThinkingSession.order(Column("createdAt").desc)
            if let category {
                query = query.filter(Column("category") == category.rawValue)
            }
            let sessions = try query.fetchAll(db)
            return try sessions.compactMap { session in
                let takes = try VoiceTake
                    .filter(Column("sessionId") == session.id)
                    .order(Column("stepIndex").asc, Column("createdAt").asc)
                    .fetchAll(db)
                if !includeEmpty && takes.isEmpty {
                    return nil
                }
                let duration = takes.reduce(0) { $0 + $1.durationSeconds }
                let preview = takes.last?.editedTranscript
                return SessionTimelineSummary(
                    session: session,
                    takeCount: takes.count,
                    totalDurationSeconds: duration,
                    takeawayPreview: preview
                )
            }
        }
    }

    public func fetchFrameworkUsageStats() throws -> [String: FrameworkUsageStats] {
        try dbQueue.read { db in
            let sessions = try ThinkingSession.fetchAll(db)
            let takeCountsBySession = Dictionary(
                grouping: try VoiceTake.fetchAll(db),
                by: \.sessionId
            ).mapValues(\.count)

            let grouped = Dictionary(grouping: sessions, by: \.frameworkId)
            var result: [String: FrameworkUsageStats] = [:]

            for (frameworkId, frameworkSessions) in grouped {
                let activeOrCompleted = frameworkSessions.filter {
                    $0.isCompleted || (takeCountsBySession[$0.id] ?? 0) > 0
                }
                guard !activeOrCompleted.isEmpty else { continue }

                let completed = activeOrCompleted.filter(\.isCompleted)
                let deltas = completed.compactMap { session -> Double? in
                    guard let delta = session.intensityDelta else { return nil }
                    return Double(delta)
                }
                let avgDelta = deltas.isEmpty ? nil : deltas.reduce(0, +) / Double(deltas.count)
                let lastUsedAt = activeOrCompleted
                    .map { $0.completedAt ?? $0.updatedAt }
                    .max()

                result[frameworkId] = FrameworkUsageStats(
                    frameworkId: frameworkId,
                    completedCount: completed.count,
                    lastUsedAt: lastUsedAt,
                    avgDelta: avgDelta
                )
            }
            return result
        }
    }

    public func fetchResumeCandidate(withinHours: Int = 48, now: Date = Date()) throws -> ResumeSessionCandidate? {
        try dbQueue.read { db in
            let cutoff = now.addingTimeInterval(-Double(withinHours) * 3600)
            let incompleteSessions = try ThinkingSession
                .filter(Column("isCompleted") == false && Column("updatedAt") >= cutoff)
                .order(Column("updatedAt").desc)
                .fetchAll(db)

            for session in incompleteSessions {
                let takeCount = try VoiceTake
                    .filter(Column("sessionId") == session.id)
                    .fetchCount(db)
                guard takeCount > 0,
                      let framework = FrameworkCatalog.framework(withId: session.frameworkId) else {
                    continue
                }
                return ResumeSessionCandidate(
                    session: session,
                    framework: framework,
                    takeCount: takeCount
                )
            }
            return nil
        }
    }

    /// Seeds realistic sample sessions when the database is empty so users can explore
    /// the vertical timeline spine and longitudinal intensity shift chart immediately.
    @discardableResult
    public func seedDemoSessionsIfEmpty() throws -> Bool {
        let existingCount = try dbQueue.read { db in
            try ThinkingSession.fetchCount(db)
        }
        guard existingCount == 0 else { return false }

        let now = Date()

        try dbQueue.write { db in
            // 1. Completed CBT Thought Record (3 days ago, 8 -> 3)
            let cbt = FrameworkCatalog.cbtThoughtRecord
            let s1Date = now.addingTimeInterval(-3 * 86_400)
            let s1 = ThinkingSession(
                id: "demo-cbt-1",
                frameworkId: cbt.id,
                frameworkName: cbt.name,
                category: cbt.category,
                title: "Pre-launch deadline anxiety",
                currentStepIndex: 4,
                intensityPre: 8,
                intensityPost: 3,
                isCompleted: true,
                createdAt: s1Date,
                updatedAt: s1Date.addingTimeInterval(360),
                completedAt: s1Date.addingTimeInterval(360)
            )
            try s1.insert(db)

            let s1Takes: [(Int, String, String?, Double)] = [
                (0, "Got two late-night bug reports right before the beta freeze.", cbt.steps[0].explorationQuestions[0], 7.4),
                (1, "It feels like the whole release is fragile and people will lose trust.", cbt.steps[1].explorationQuestions[0], 6.1),
                (2, "Only one non-critical edge case actually reproduces; 95% of tests are green.", cbt.steps[2].explorationQuestions[1], 8.2),
                (3, "If a teammate showed me this, I'd call it normal pre-launch polish, not failure.", cbt.steps[3].explorationQuestions[0], 7.0),
                (4, "Fix the single edge case tomorrow morning and ship the beta at noon.", cbt.steps[4].explorationQuestions[0], 5.5)
            ]
            for (idx, text, q, dur) in s1Takes {
                let step = cbt.steps[idx]
                try VoiceTake(
                    sessionId: s1.id,
                    stepId: step.id,
                    stepIndex: idx,
                    stepTitle: step.title,
                    roleBadge: step.roleBadge,
                    promptQuestion: q,
                    rawTranscript: text,
                    editedTranscript: text,
                    durationSeconds: dur,
                    whisperModel: "demo",
                    createdAt: s1Date.addingTimeInterval(Double(idx + 1) * 45),
                    updatedAt: s1Date.addingTimeInterval(Double(idx + 1) * 45)
                ).insert(db)
            }

            // 2. Completed RAIN Emotional Check-In (1 day ago, 7 -> 3)
            let rain = FrameworkCatalog.rainEmotionalCheckIn
            let s2Date = now.addingTimeInterval(-1 * 86_400)
            let s2 = ThinkingSession(
                id: "demo-rain-1",
                frameworkId: rain.id,
                frameworkName: rain.name,
                category: rain.category,
                title: "Afternoon overwhelm reset",
                currentStepIndex: 3,
                intensityPre: 7,
                intensityPost: 3,
                isCompleted: true,
                createdAt: s2Date,
                updatedAt: s2Date.addingTimeInterval(240),
                completedAt: s2Date.addingTimeInterval(240)
            )
            try s2.insert(db)

            let s2Takes: [(Int, String, String?, Double)] = [
                (0, "Restless and stretched thin after four back-to-back calls.", rain.steps[0].explorationQuestions[0], 5.0),
                (1, "Trying to let the tension sit without immediately opening another tab.", rain.steps[1].explorationQuestions[0], 4.8),
                (2, "Tight shoulders and shallow breathing—mostly needing unhurried focus time.", rain.steps[2].explorationQuestions[1], 6.4),
                (3, "Take a 15-minute walk outside before touching messages.", rain.steps[3].explorationQuestions[1], 4.2)
            ]
            for (idx, text, q, dur) in s2Takes {
                let step = rain.steps[idx]
                try VoiceTake(
                    sessionId: s2.id,
                    stepId: step.id,
                    stepIndex: idx,
                    stepTitle: step.title,
                    roleBadge: step.roleBadge,
                    promptQuestion: q,
                    rawTranscript: text,
                    editedTranscript: text,
                    durationSeconds: dur,
                    whisperModel: "demo",
                    createdAt: s2Date.addingTimeInterval(Double(idx + 1) * 40),
                    updatedAt: s2Date.addingTimeInterval(Double(idx + 1) * 40)
                ).insert(db)
            }

            // 3. In-progress Pre-Mortem (today, step 3 active)
            let pm = FrameworkCatalog.preMortemSecondOrder
            let s3Date = now.addingTimeInterval(-1800)
            let s3 = ThinkingSession(
                id: "demo-pm-1",
                frameworkId: pm.id,
                frameworkName: pm.name,
                category: pm.category,
                title: "On-device vs cloud sync architecture",
                currentStepIndex: 2,
                intensityPre: 6,
                intensityPost: nil,
                isCompleted: false,
                createdAt: s3Date,
                updatedAt: s3Date.addingTimeInterval(120),
                completedAt: nil
            )
            try s3.insert(db)

            let s3Takes: [(Int, String, String?, Double)] = [
                (0, "Keep MarginVoice 100% local SQLite + WhisperKit for v1, deferring sync.", pm.steps[0].explorationQuestions[0], 6.5),
                (1, "If it fails in 6 months, it's because switching between Mac and iPhone felt manual.", pm.steps[1].explorationQuestions[0], 7.1)
            ]
            for (idx, text, q, dur) in s3Takes {
                let step = pm.steps[idx]
                try VoiceTake(
                    sessionId: s3.id,
                    stepId: step.id,
                    stepIndex: idx,
                    stepTitle: step.title,
                    roleBadge: step.roleBadge,
                    promptQuestion: q,
                    rawTranscript: text,
                    editedTranscript: text,
                    durationSeconds: dur,
                    whisperModel: "demo",
                    createdAt: s3Date.addingTimeInterval(Double(idx + 1) * 45),
                    updatedAt: s3Date.addingTimeInterval(Double(idx + 1) * 45)
                ).insert(db)
            }

            // 4. Completed Seed Unpacking (2 days ago, clarity 3 -> 8)
            let seed = FrameworkCatalog.seedUnpacking
            let s4Date = now.addingTimeInterval(-2 * 86_400)
            let s4 = ThinkingSession(
                id: "demo-seed-1",
                frameworkId: seed.id,
                frameworkName: seed.name,
                category: seed.category,
                title: "Offline-first voice diffing for notes",
                currentStepIndex: 3,
                intensityPre: 3,
                intensityPost: 8,
                isCompleted: true,
                createdAt: s4Date,
                updatedAt: s4Date.addingTimeInterval(300),
                completedAt: s4Date.addingTimeInterval(300)
            )
            try s4.insert(db)

            let s4Takes: [(Int, String, String?, Double)] = [
                (0, "What if MarginVoice showed how your spoken thesis evolved across takes instead of replacing old drafts?", seed.steps[0].explorationQuestions[0], 6.2),
                (1, "Right now re-recording or editing a note erases the messy middle where the best insights happened.", seed.steps[1].explorationQuestions[0], 5.8),
                (2, "It is a lightweight chronological take history per step, not a heavy git-style merge UI.", seed.steps[2].explorationQuestions[1], 5.1),
                (3, "Test appending timestamped takes on a single framework step and inspect the exported Markdown flow.", seed.steps[3].explorationQuestions[1], 4.7)
            ]
            for (idx, text, q, dur) in s4Takes {
                let step = seed.steps[idx]
                try VoiceTake(
                    sessionId: s4.id,
                    stepId: step.id,
                    stepIndex: idx,
                    stepTitle: step.title,
                    roleBadge: step.roleBadge,
                    promptQuestion: q,
                    rawTranscript: text,
                    editedTranscript: text,
                    durationSeconds: dur,
                    whisperModel: "demo",
                    createdAt: s4Date.addingTimeInterval(Double(idx + 1) * 45),
                    updatedAt: s4Date.addingTimeInterval(Double(idx + 1) * 45)
                ).insert(db)
            }
        }
        return true
    }
}
