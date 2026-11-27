import Foundation
import GRDB

public enum MarginaliaStoreError: Error, LocalizedError {
    case noteNotFound(String)
    case documentNotFound(String)

    public var errorDescription: String? {
        switch self {
        case .noteNotFound(let id):
            return "Note not found: \(id)"
        case .documentNotFound(let id):
            return "Document not found: \(id)"
        }
    }
}

public final class MarginaliaStore: Sendable {
    private let dbQueue: DatabaseQueue

    public init(databaseManager: DatabaseManager) {
        self.dbQueue = databaseManager.dbQueue
    }

    public func upsertDocument(from parsed: ParsedDocument) throws -> DocumentRecord {
        try dbQueue.write { db in
            let now = Date()
            var existing: DocumentRecord?

            if let path = parsed.filePath {
                existing = try DocumentRecord
                    .filter(Column("filePath") == path)
                    .fetchOne(db)
            }
            if existing == nil {
                existing = try DocumentRecord
                    .filter(Column("contentHash") == parsed.contentHash)
                    .fetchOne(db)
            }

            if var record = existing {
                record.title = parsed.title
                record.sourceKind = parsed.sourceKind
                if let path = parsed.filePath {
                    record.filePath = path
                }
                record.contentHash = parsed.contentHash
                if let rawContent = parsed.rawContent {
                    record.rawContent = rawContent
                }
                record.updatedAt = now
                try record.update(db)
                return record
            } else {
                let record = DocumentRecord(
                    title: parsed.title,
                    sourceKind: parsed.sourceKind,
                    filePath: parsed.filePath,
                    contentHash: parsed.contentHash,
                    rawContent: parsed.rawContent,
                    createdAt: now,
                    updatedAt: now
                )
                try record.insert(db)
                return record
            }
        }
    }

    public func fetchDocuments() throws -> [DocumentRecord] {
        try dbQueue.read { db in
            try DocumentRecord
                .order(Column("updatedAt").desc)
                .fetchAll(db)
        }
    }

    public func deleteDocument(documentId: String) throws {
        try dbQueue.write { db in
            _ = try DocumentRecord.deleteOne(db, key: documentId)
        }
    }

    public func ensureAnchor(documentId: String, block: ReaderBlock) throws -> AnchorRecord {
        try dbQueue.write { db in
            try ensureAnchorInTransaction(db: db, documentId: documentId, block: block)
        }
    }

    public func createNote(
        documentId: String,
        block: ReaderBlock,
        transcript: String,
        audioPath: String? = nil,
        durationSeconds: Double = 0,
        whisperModel: String? = nil
    ) throws -> AnchoredNote {
        let trimmed = transcript.trimmingCharacters(in: .whitespacesAndNewlines)
        return try dbQueue.write { db in
            let anchor = try ensureAnchorInTransaction(db: db, documentId: documentId, block: block)
            let now = Date()
            let note = NoteRecord(
                documentId: documentId,
                anchorId: anchor.id,
                transcript: trimmed,
                audioPath: audioPath,
                durationSeconds: durationSeconds,
                whisperModel: whisperModel,
                createdAt: now,
                updatedAt: now
            )
            try note.insert(db)

            try db.execute(
                sql: "UPDATE documents SET updatedAt = ? WHERE id = ?",
                arguments: [now, documentId]
            )
            return AnchoredNote(note: note, anchor: anchor)
        }
    }

    public func updateNoteTranscript(noteId: String, transcript: String) throws -> NoteRecord {
        try dbQueue.write { db in
            guard var note = try NoteRecord.fetchOne(db, key: noteId) else {
                throw MarginaliaStoreError.noteNotFound(noteId)
            }
            note.transcript = transcript.trimmingCharacters(in: .whitespacesAndNewlines)
            note.updatedAt = Date()
            try note.update(db)
            return note
        }
    }

    public func deleteNote(noteId: String) throws {
        try dbQueue.write { db in
            guard let note = try NoteRecord.fetchOne(db, key: noteId) else { return }
            _ = try NoteRecord.deleteOne(db, key: noteId)
            let remaining = try NoteRecord
                .filter(Column("anchorId") == note.anchorId)
                .fetchCount(db)
            if remaining == 0 {
                _ = try AnchorRecord.deleteOne(db, key: note.anchorId)
            }
        }
    }

    public func fetchAnchoredNotes(documentId: String) throws -> [AnchoredNote] {
        try dbQueue.read { db in
            let sql = """
                SELECT notes.*, anchors.id AS a_id, anchors.documentId AS a_documentId,
                       anchors.stableKey AS a_stableKey, anchors.blockIndex AS a_blockIndex,
                       anchors.blockKind AS a_blockKind, anchors.headingPath AS a_headingPath,
                       anchors.pageNumber AS a_pageNumber, anchors.excerpt AS a_excerpt,
                       anchors.createdAt AS a_createdAt
                FROM notes
                JOIN anchors ON anchors.id = notes.anchorId
                WHERE notes.documentId = ?
                ORDER BY anchors.blockIndex ASC, notes.createdAt ASC
                """
            let rows = try Row.fetchAll(db, sql: sql, arguments: [documentId])
            return try rows.map { row in
                let note = try NoteRecord(row: row)
                let anchor = AnchorRecord(
                    id: row["a_id"],
                    documentId: row["a_documentId"],
                    stableKey: row["a_stableKey"],
                    blockIndex: row["a_blockIndex"],
                    blockKind: BlockKind(rawValue: row["a_blockKind"]) ?? .paragraph,
                    headingPath: row["a_headingPath"],
                    pageNumber: row["a_pageNumber"],
                    excerpt: row["a_excerpt"],
                    createdAt: row["a_createdAt"]
                )
                return AnchoredNote(note: note, anchor: anchor)
            }
        }
    }

    public func noteCountsByAnchorKey(documentId: String) throws -> [String: Int] {
        try dbQueue.read { db in
            let sql = """
                SELECT anchors.stableKey AS stableKey, COUNT(notes.id) AS noteCount
                FROM notes
                JOIN anchors ON anchors.id = notes.anchorId
                WHERE notes.documentId = ?
                GROUP BY anchors.stableKey
                """
            let rows = try Row.fetchAll(db, sql: sql, arguments: [documentId])
            var result: [String: Int] = [:]
            for row in rows {
                let key: String = row["stableKey"]
                let count: Int = row["noteCount"]
                result[key] = count
            }
            return result
        }
    }

    private func ensureAnchorInTransaction(
        db: Database,
        documentId: String,
        block: ReaderBlock
    ) throws -> AnchorRecord {
        if var existing = try AnchorRecord
            .filter(Column("documentId") == documentId && Column("stableKey") == block.stableKey)
            .fetchOne(db)
        {
            existing.blockIndex = block.index
            existing.blockKind = block.kind
            existing.headingPath = block.headingPath
            existing.pageNumber = block.pageNumber
            existing.excerpt = block.excerpt
            try existing.update(db)
            return existing
        }

        let anchor = AnchorRecord(
            documentId: documentId,
            stableKey: block.stableKey,
            blockIndex: block.index,
            blockKind: block.kind,
            headingPath: block.headingPath,
            pageNumber: block.pageNumber,
            excerpt: block.excerpt
        )
        try anchor.insert(db)
        return anchor
    }
}
