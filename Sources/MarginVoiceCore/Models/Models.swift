import Foundation
import GRDB

public enum DocumentSourceKind: String, Codable, Sendable, CaseIterable {
    case markdown
    case plaintext
    case pdf
    case pasted
}

public enum BlockKind: String, Codable, Sendable {
    case heading
    case paragraph
    case code
    case blockquote
    case listItem
    case pdfPage
}

public struct DocumentRecord: Codable, FetchableRecord, PersistableRecord, Identifiable, Hashable, Sendable {
    public static let databaseTableName = "documents"

    public var id: String
    public var title: String
    public var sourceKind: DocumentSourceKind
    public var filePath: String?
    public var contentHash: String
    public var rawContent: String?
    public var createdAt: Date
    public var updatedAt: Date

    public init(
        id: String = UUID().uuidString,
        title: String,
        sourceKind: DocumentSourceKind,
        filePath: String? = nil,
        contentHash: String,
        rawContent: String? = nil,
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.title = title
        self.sourceKind = sourceKind
        self.filePath = filePath
        self.contentHash = contentHash
        self.rawContent = rawContent
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}

public struct AnchorRecord: Codable, FetchableRecord, PersistableRecord, Identifiable, Hashable, Sendable {
    public static let databaseTableName = "anchors"

    public var id: String
    public var documentId: String
    public var stableKey: String
    public var blockIndex: Int
    public var blockKind: BlockKind
    public var headingPath: String
    public var pageNumber: Int?
    public var excerpt: String
    public var createdAt: Date

    public init(
        id: String = UUID().uuidString,
        documentId: String,
        stableKey: String,
        blockIndex: Int,
        blockKind: BlockKind,
        headingPath: String = "",
        pageNumber: Int? = nil,
        excerpt: String,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.documentId = documentId
        self.stableKey = stableKey
        self.blockIndex = blockIndex
        self.blockKind = blockKind
        self.headingPath = headingPath
        self.pageNumber = pageNumber
        self.excerpt = excerpt
        self.createdAt = createdAt
    }
}

public struct NoteRecord: Codable, FetchableRecord, PersistableRecord, Identifiable, Hashable, Sendable {
    public static let databaseTableName = "notes"

    public var id: String
    public var documentId: String
    public var anchorId: String
    public var transcript: String
    public var audioPath: String?
    public var durationSeconds: Double
    public var whisperModel: String?
    public var createdAt: Date
    public var updatedAt: Date

    public init(
        id: String = UUID().uuidString,
        documentId: String,
        anchorId: String,
        transcript: String,
        audioPath: String? = nil,
        durationSeconds: Double = 0,
        whisperModel: String? = nil,
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.documentId = documentId
        self.anchorId = anchorId
        self.transcript = transcript
        self.audioPath = audioPath
        self.durationSeconds = durationSeconds
        self.whisperModel = whisperModel
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}

public struct AnchoredNote: Codable, Hashable, Identifiable, Sendable {
    public var note: NoteRecord
    public var anchor: AnchorRecord

    public var id: String { note.id }

    public init(note: NoteRecord, anchor: AnchorRecord) {
        self.note = note
        self.anchor = anchor
    }
}

public struct ReaderBlock: Identifiable, Hashable, Sendable {
    public var id: String { stableKey }
    public let stableKey: String
    public let index: Int
    public let kind: BlockKind
    public let headingLevel: Int?
    public let headingPath: String
    public let pageNumber: Int?
    public let text: String
    public let excerpt: String
    public let contentFingerprint: String

    public init(
        stableKey: String,
        index: Int,
        kind: BlockKind,
        headingLevel: Int? = nil,
        headingPath: String = "",
        pageNumber: Int? = nil,
        text: String,
        excerpt: String,
        contentFingerprint: String
    ) {
        self.stableKey = stableKey
        self.index = index
        self.kind = kind
        self.headingLevel = headingLevel
        self.headingPath = headingPath
        self.pageNumber = pageNumber
        self.text = text
        self.excerpt = excerpt
        self.contentFingerprint = contentFingerprint
    }
}

public struct ParsedDocument: Sendable {
    public let title: String
    public let sourceKind: DocumentSourceKind
    public let filePath: String?
    public let contentHash: String
    public let rawContent: String?
    public let blocks: [ReaderBlock]

    public init(
        title: String,
        sourceKind: DocumentSourceKind,
        filePath: String? = nil,
        contentHash: String,
        rawContent: String? = nil,
        blocks: [ReaderBlock]
    ) {
        self.title = title
        self.sourceKind = sourceKind
        self.filePath = filePath
        self.contentHash = contentHash
        self.rawContent = rawContent
        self.blocks = blocks
    }
}
