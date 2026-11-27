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

        return migrator
    }
}
