import Foundation
import XCTest
@testable import MarginVoiceCore

final class DocumentParserTests: XCTestCase {
    func testMarkdownParsesHeadingsParagraphsCodeAndQuotes() {
        let md = """
        # Top Title

        First paragraph of text.

        ## Architecture

        > Important quote here.

        ```swift
        let x = 42
        ```

        - Item one
        - Item two
        """

        let parsed = DocumentParser.parseText(md, sourceKind: .markdown)
        XCTAssertEqual(parsed.title, "Top Title")
        XCTAssertEqual(parsed.blocks.count, 6)
        XCTAssertEqual(parsed.blocks[0].kind, .heading)
        XCTAssertEqual(parsed.blocks[0].headingLevel, 1)
        XCTAssertEqual(parsed.blocks[1].kind, .paragraph)
        XCTAssertEqual(parsed.blocks[1].headingPath, "Top Title")
        XCTAssertEqual(parsed.blocks[2].kind, .heading)
        XCTAssertEqual(parsed.blocks[2].headingPath, "Top Title > Architecture")
        XCTAssertEqual(parsed.blocks[3].kind, .blockquote)
        XCTAssertEqual(parsed.blocks[3].headingPath, "Top Title > Architecture")
        XCTAssertEqual(parsed.blocks[4].kind, .code)
        XCTAssertEqual(parsed.blocks[5].kind, .listItem)
    }

    func testDuplicateParagraphsGetUniqueStableKeys() {
        let md = """
        Repeated paragraph.

        Repeated paragraph.
        """
        let parsed = DocumentParser.parseText(md, title: "Dupes", sourceKind: .plaintext)
        XCTAssertEqual(parsed.blocks.count, 2)
        XCTAssertNotEqual(parsed.blocks[0].stableKey, parsed.blocks[1].stableKey)
    }

    func testAnchorResolverFallsBackToVisibleThenFirstBodyBlock() {
        let md = """
        # Heading

        Body one.

        Body two.
        """
        let parsed = DocumentParser.parseText(md, sourceKind: .markdown)
        let resolver = AnchorResolver()

        let resolvedExplicit = resolver.resolveActiveBlock(
            blocks: parsed.blocks,
            selectedBlockKey: parsed.blocks[2].stableKey,
            visibleBlockKeys: [parsed.blocks[1].stableKey]
        )
        XCTAssertEqual(resolvedExplicit?.stableKey, parsed.blocks[2].stableKey)

        let resolvedVisible = resolver.resolveActiveBlock(
            blocks: parsed.blocks,
            selectedBlockKey: nil,
            visibleBlockKeys: [parsed.blocks[1].stableKey]
        )
        XCTAssertEqual(resolvedVisible?.stableKey, parsed.blocks[1].stableKey)

        let resolvedFallback = resolver.resolveActiveBlock(
            blocks: parsed.blocks,
            selectedBlockKey: nil,
            visibleBlockKeys: []
        )
        XCTAssertEqual(resolvedFallback?.stableKey, parsed.blocks[1].stableKey)
    }
}
