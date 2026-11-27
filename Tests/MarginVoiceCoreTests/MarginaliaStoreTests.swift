import Foundation
import XCTest
@testable import MarginVoiceCore

final class MarginaliaStoreTests: XCTestCase {
    func testDocumentAnchorAndNoteCRUD() throws {
        let db = try DatabaseManager(path: nil)
        let store = MarginaliaStore(databaseManager: db)

        let parsed = DocumentParser.parseText(
            "# Demo\n\nFirst body paragraph.\n\nSecond body paragraph.",
            sourceKind: .markdown
        )
        let doc = try store.upsertDocument(from: parsed)
        XCTAssertEqual(doc.title, "Demo")

        let block = parsed.blocks[1]
        let created = try store.createNote(
            documentId: doc.id,
            block: block,
            transcript: "Check how this interacts with SQLite.",
            audioPath: nil,
            durationSeconds: 2.4,
            whisperModel: "openai_whisper-base.en"
        )
        XCTAssertEqual(created.anchor.stableKey, block.stableKey)

        let fetched = try store.fetchAnchoredNotes(documentId: doc.id)
        XCTAssertEqual(fetched.count, 1)
        XCTAssertEqual(fetched[0].note.transcript, "Check how this interacts with SQLite.")

        let updated = try store.updateNoteTranscript(
            noteId: created.note.id,
            transcript: "Verified against GRDB schema."
        )
        XCTAssertEqual(updated.transcript, "Verified against GRDB schema.")

        let counts = try store.noteCountsByAnchorKey(documentId: doc.id)
        XCTAssertEqual(counts[block.stableKey], 1)

        try store.deleteNote(noteId: created.note.id)
        XCTAssertTrue(try store.fetchAnchoredNotes(documentId: doc.id).isEmpty)
        XCTAssertTrue(try store.noteCountsByAnchorKey(documentId: doc.id).isEmpty)
    }
}
