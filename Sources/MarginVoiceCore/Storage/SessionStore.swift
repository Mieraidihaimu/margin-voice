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

            session.updatedAt = now
            try session.update(db)
            return take
        }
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

    public func fetchTimelineSummaries(category: FrameworkCategory? = nil) throws -> [SessionTimelineSummary] {
        try dbQueue.read { db in
            var query = ThinkingSession.order(Column("createdAt").desc)
            if let category {
                query = query.filter(Column("category") == category.rawValue)
            }
            let sessions = try query.fetchAll(db)
            return try sessions.map { session in
                let takes = try VoiceTake
                    .filter(Column("sessionId") == session.id)
                    .order(Column("stepIndex").asc, Column("createdAt").asc)
                    .fetchAll(db)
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
}
