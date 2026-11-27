import Foundation
import XCTest
@testable import MarginVoiceCore

final class MarkdownExporterTests: XCTestCase {
    func testExportGroupsBySectionAndBlockquotesExcerpt() {
        let doc = DocumentRecord(
            id: "doc-1",
            title: "Raft Paper Notes",
            sourceKind: .markdown,
            filePath: "/tmp/raft.md",
            contentHash: "abc123"
        )
        let anchor1 = AnchorRecord(
            id: "a-1",
            documentId: doc.id,
            stableKey: "p-111",
            blockIndex: 2,
            blockKind: .paragraph,
            headingPath: "Leader Election",
            excerpt: "Raft uses randomized election timeouts to avoid split votes."
        )
        let note1 = NoteRecord(
            id: "n-1",
            documentId: doc.id,
            anchorId: anchor1.id,
            transcript: "Compare this with Paxos proposer backoff.",
            createdAt: Date(timeIntervalSince1970: 1_700_000_000)
        )

        let md = MarkdownExporter.export(
            document: doc,
            anchoredNotes: [AnchoredNote(note: note1, anchor: anchor1)],
            exportedAt: Date(timeIntervalSince1970: 1_700_000_100)
        )

        XCTAssertTrue(md.contains("# Marginalia: Raft Paper Notes"))
        XCTAssertTrue(md.contains("## Leader Election"))
        XCTAssertTrue(md.contains("### Paragraph 3"))
        XCTAssertTrue(md.contains("> Raft uses randomized election timeouts to avoid split votes."))
        XCTAssertTrue(md.contains("Compare this with Paxos proposer backoff."))
        XCTAssertEqual(MarkdownExporter.suggestedFilename(for: doc), "raft-notes.md")
    }
}
