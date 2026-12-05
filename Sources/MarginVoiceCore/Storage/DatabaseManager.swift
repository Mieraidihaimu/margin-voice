import Foundation
import GRDB

public final class DatabaseManager: Sendable {
    public let dbQueue: DatabaseQueue

    public init(path: String? = nil) throws {
        if let path {
            let url = URL(fileURLWithPath: path)
            try FileManager.default.createDirectory(
                at: url.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            var config = Configuration()
            config.foreignKeysEnabled = true
            dbQueue = try DatabaseQueue(path: path, configuration: config)
        } else {
            var config = Configuration()
            config.foreignKeysEnabled = true
            dbQueue = try DatabaseQueue(configuration: config)
        }
        try Self.migrator.migrate(dbQueue)
    }

    public static func defaultDatabaseURL() throws -> URL {
        let appSupport = try FileManager.default.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )
        let dir = appSupport.appendingPathComponent("MarginVoice", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("marginvoice.sqlite")
    }

    public static func audioClipsDirectoryURL() throws -> URL {
        let appSupport = try FileManager.default.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )
        let dir = appSupport
            .appendingPathComponent("MarginVoice", isDirectory: true)
            .appendingPathComponent("AudioClips", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    public static func practiceAudioDirectoryURL() throws -> URL {
        let appSupport = try FileManager.default.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )
        let dir = appSupport
            .appendingPathComponent("MarginVoice", isDirectory: true)
            .appendingPathComponent("PracticeClips", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    private static var migrator: DatabaseMigrator {
        var migrator = DatabaseMigrator()

        migrator.registerMigration("v1_initial") { db in
            try db.create(table: "documents") { t in
                t.primaryKey("id", .text).notNull()
                t.column("title", .text).notNull()
                t.column("sourceKind", .text).notNull()
                t.column("filePath", .text)
                t.column("contentHash", .text).notNull()
                t.column("rawContent", .text)
                t.column("createdAt", .datetime).notNull()
                t.column("updatedAt", .datetime).notNull()
            }
            try db.create(index: "idx_documents_filePath", on: "documents", columns: ["filePath"])
            try db.create(index: "idx_documents_contentHash", on: "documents", columns: ["contentHash"])

            try db.create(table: "anchors") { t in
                t.primaryKey("id", .text).notNull()
                t.column("documentId", .text)
                    .notNull()
                    .references("documents", onDelete: .cascade)
                t.column("stableKey", .text).notNull()
                t.column("blockIndex", .integer).notNull()
                t.column("blockKind", .text).notNull()
                t.column("headingPath", .text).notNull().defaults(to: "")
                t.column("pageNumber", .integer)
                t.column("excerpt", .text).notNull()
                t.column("createdAt", .datetime).notNull()
                t.uniqueKey(["documentId", "stableKey"])
            }
            try db.create(index: "idx_anchors_document_block", on: "anchors", columns: ["documentId", "blockIndex"])

            try db.create(table: "notes") { t in
                t.primaryKey("id", .text).notNull()
                t.column("documentId", .text)
                    .notNull()
                    .references("documents", onDelete: .cascade)
                t.column("anchorId", .text)
                    .notNull()
                    .references("anchors", onDelete: .cascade)
                t.column("transcript", .text).notNull()
                t.column("audioPath", .text)
                t.column("durationSeconds", .double).notNull().defaults(to: 0)
                t.column("whisperModel", .text)
                t.column("createdAt", .datetime).notNull()
                t.column("updatedAt", .datetime).notNull()
            }
            try db.create(index: "idx_notes_document_created", on: "notes", columns: ["documentId", "createdAt"])
            try db.create(index: "idx_notes_anchor", on: "notes", columns: ["anchorId"])
        }

        migrator.registerMigration("v2_frameworks") { db in
            try db.create(table: "thinking_sessions") { t in
                t.primaryKey("id", .text).notNull()
                t.column("frameworkId", .text).notNull()
                t.column("frameworkName", .text).notNull()
                t.column("category", .text).notNull()
                t.column("title", .text).notNull()
                t.column("currentStepIndex", .integer).notNull().defaults(to: 0)
                t.column("intensityPre", .integer)
                t.column("intensityPost", .integer)
                t.column("isCompleted", .boolean).notNull().defaults(to: false)
                t.column("createdAt", .datetime).notNull()
                t.column("updatedAt", .datetime).notNull()
                t.column("completedAt", .datetime)
            }
            try db.create(index: "idx_sessions_created", on: "thinking_sessions", columns: ["createdAt"])
            try db.create(index: "idx_sessions_framework", on: "thinking_sessions", columns: ["frameworkId"])

            try db.create(table: "voice_takes") { t in
                t.primaryKey("id", .text).notNull()
                t.column("sessionId", .text)
                    .notNull()
                    .references("thinking_sessions", onDelete: .cascade)
                t.column("stepId", .text).notNull()
                t.column("stepIndex", .integer).notNull()
                t.column("stepTitle", .text).notNull()
                t.column("roleBadge", .text).notNull()
                t.column("promptQuestion", .text)
                t.column("rawTranscript", .text).notNull()
                t.column("editedTranscript", .text).notNull()
                t.column("audioPath", .text)
                t.column("durationSeconds", .double).notNull().defaults(to: 0)
                t.column("whisperModel", .text)
                t.column("createdAt", .datetime).notNull()
                t.column("updatedAt", .datetime).notNull()
            }
            try db.create(
                index: "idx_takes_session_step",
                on: "voice_takes",
                columns: ["sessionId", "stepIndex", "createdAt"]
            )
        }

        migrator.registerMigration("v3_writing_practice") { db in
            try db.create(table: "writing_attempt") { t in
                t.primaryKey("id", .text).notNull()
                t.column("bite_id", .text).notNull().indexed()
                t.column("drill_id", .text).notNull()
                t.column("input_mode", .text).notNull()
                t.column("transcript", .text).notNull()
                t.column("audio_filename", .text)
                t.column("duration_seconds", .double).notNull().defaults(to: 0)
                t.column("rubric_results_json", .text).notNull()
                t.column("rubric_score", .double).notNull()
                t.column("confidence", .integer).notNull()
                t.column("reflection_note", .text)
                t.column("created_at", .datetime).notNull().indexed()
            }

            try db.create(table: "writing_mastery") { t in
                t.primaryKey("bite_id", .text).notNull()
                t.column("attempts_count", .integer).notNull().defaults(to: 0)
                t.column("leitner_box", .integer).notNull().defaults(to: 0)
                t.column("last_rubric_score", .double).notNull().defaults(to: 0)
                t.column("last_practiced_at", .datetime)
                t.column("next_review_at", .datetime).indexed()
            }
        }

        migrator.registerMigration("v4_reading_training") { db in
            try db.create(table: "reading_passage") { t in
                t.primaryKey("id", .text).notNull()
                t.column("title", .text).notNull()
                t.column("source", .text).notNull()
                t.column("difficulty", .integer).notNull().defaults(to: 3)
                t.column("word_count", .integer).notNull()
                t.column("body_markdown", .text).notNull()
                t.column("expected_concepts_json", .text).notNull()
                t.column("created_at", .datetime).notNull()
            }

            try db.create(table: "reading_attempt") { t in
                t.primaryKey("id", .text).notNull()
                t.column("passage_id", .text).notNull().indexed()
                t.column("mode", .text).notNull().indexed()
                t.column("target_wpm", .integer).notNull()
                t.column("raw_wpm", .double).notNull()
                t.column("comprehension_score", .double).notNull()
                t.column("effective_wpm", .double).notNull()
                t.column("chunk_size", .integer).notNull()
                t.column("reading_duration_sec", .double).notNull()
                t.column("oral_transcript", .text)
                t.column("matched_concepts_json", .text)
                t.column("created_at", .datetime).notNull().indexed()
            }

            try db.create(table: "reading_profile") { t in
                t.primaryKey("mode", .text).notNull()
                t.column("current_target_wpm", .integer).notNull()
                t.column("baseline_wpm", .double)
                t.column("consecutive_pass_streak", .integer).notNull().defaults(to: 0)
                t.column("preferred_chunk_size", .integer).notNull().defaults(to: 3)
                t.column("updated_at", .datetime).notNull()
            }
        }

        return migrator
    }
}
