import CryptoKit
import Foundation
import PDFKit

public enum DocumentParserError: Error, LocalizedError {
    case unreadableFile(String)
    case invalidPDF(String)

    public var errorDescription: String? {
        switch self {
        case .unreadableFile(let path):
            return "Could not read file at \(path)"
        case .invalidPDF(let path):
            return "Could not open PDF at \(path)"
        }
    }
}

public enum DocumentParser {
    public static func parseFile(at url: URL) throws -> ParsedDocument {
        let ext = url.pathExtension.lowercased()
        if ext == "pdf" {
            return try parsePDF(at: url)
        }

        let data: Data
        do {
            data = try Data(contentsOf: url)
        } catch {
            throw DocumentParserError.unreadableFile(url.path)
        }

        let text = String(data: data, encoding: .utf8) ?? String(decoding: data, as: UTF8.self)
        let kind: DocumentSourceKind = ["md", "markdown", "mdown"].contains(ext) ? .markdown : .plaintext
        let defaultTitle = url.deletingPathExtension().lastPathComponent
        return parseText(
            text,
            title: defaultTitle,
            sourceKind: kind,
            filePath: url.path
        )
    }

    public static func parseText(
        _ rawText: String,
        title: String? = nil,
        sourceKind: DocumentSourceKind = .markdown,
        filePath: String? = nil
    ) -> ParsedDocument {
        let normalized = rawText
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
        let contentHash = sha256Hex(normalized)
        let blocks = parseMarkdownAndPlainTextBlocks(normalized, treatAsMarkdown: sourceKind != .plaintext)
        let resolvedTitle = resolveTitle(explicit: title, blocks: blocks, fallback: "Untitled Article")

        return ParsedDocument(
            title: resolvedTitle,
            sourceKind: sourceKind,
            filePath: filePath,
            contentHash: contentHash,
            rawContent: normalized,
            blocks: blocks
        )
    }

    public static func parsePDF(at url: URL) throws -> ParsedDocument {
        guard let pdf = PDFDocument(url: url), let data = try? Data(contentsOf: url) else {
            throw DocumentParserError.invalidPDF(url.path)
        }

        let contentHash = sha256Hex(data)
        var blocks: [ReaderBlock] = []
        var usedKeys: [String: Int] = [:]
        var globalIndex = 0

        for pageIdx in 0..<pdf.pageCount {
            let pageNumber = pageIdx + 1
            guard let page = pdf.page(at: pageIdx) else { continue }
            let rawPageText = (page.string ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            let paragraphs = splitPDFPageIntoBlocks(rawPageText)

            if paragraphs.isEmpty {
                let text = "[Page \(pageNumber) — no selectable text]"
                let key = makeStableKey(prefix: "pdf-p\(pageNumber)", text: text, usedKeys: &usedKeys)
                blocks.append(
                    ReaderBlock(
                        stableKey: key,
                        index: globalIndex,
                        kind: .pdfPage,
                        headingPath: "Page \(pageNumber)",
                        pageNumber: pageNumber,
                        text: text,
                        excerpt: text,
                        contentFingerprint: shortHash(text)
                    )
                )
                globalIndex += 1
            } else {
                for paragraph in paragraphs {
                    let key = makeStableKey(prefix: "pdf-p\(pageNumber)", text: paragraph, usedKeys: &usedKeys)
                    blocks.append(
                        ReaderBlock(
                            stableKey: key,
                            index: globalIndex,
                            kind: .pdfPage,
                            headingPath: "Page \(pageNumber)",
                            pageNumber: pageNumber,
                            text: paragraph,
                            excerpt: makeExcerpt(paragraph),
                            contentFingerprint: shortHash(paragraph)
                        )
                    )
                    globalIndex += 1
                }
            }
        }

        let docTitle = (pdf.documentAttributes?[PDFDocumentAttribute.titleAttribute] as? String)?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let fallbackTitle = url.deletingPathExtension().lastPathComponent
        let title = (docTitle?.isEmpty == false ? docTitle! : fallbackTitle)

        return ParsedDocument(
            title: title,
            sourceKind: .pdf,
            filePath: url.path,
            contentHash: contentHash,
            rawContent: nil,
            blocks: blocks
        )
    }

    // MARK: - Block Splitting

    private static func parseMarkdownAndPlainTextBlocks(
        _ text: String,
        treatAsMarkdown: Bool
    ) -> [ReaderBlock] {
        let lines = text.components(separatedBy: "\n")
        var blocks: [ReaderBlock] = []
        var usedKeys: [String: Int] = [:]
        var headingStack: [(level: Int, title: String)] = []

        var buffer: [String] = []
        var inCodeFence = false
        var codeFenceDelimiter = ""
        var codeLines: [String] = []

        func currentHeadingPath() -> String {
            headingStack.map(\.title).joined(separator: " > ")
        }

        func flushParagraphBuffer() {
            let joined = buffer.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
            buffer.removeAll(keepingCapacity: true)
            guard !joined.isEmpty else { return }

            let kind: BlockKind
            if treatAsMarkdown, joined.split(separator: "\n").allSatisfy({ $0.trimmingCharacters(in: .whitespaces).hasPrefix(">") }) {
                kind = .blockquote
            } else if treatAsMarkdown, isListBlock(joined) {
                kind = .listItem
            } else {
                kind = .paragraph
            }

            let idx = blocks.count
            let key = makeStableKey(prefix: kind == .blockquote ? "q" : (kind == .listItem ? "li" : "p"), text: joined, usedKeys: &usedKeys)
            blocks.append(
                ReaderBlock(
                    stableKey: key,
                    index: idx,
                    kind: kind,
                    headingPath: currentHeadingPath(),
                    text: joined,
                    excerpt: makeExcerpt(joined),
                    contentFingerprint: shortHash(joined)
                )
            )
        }

        for line in lines {
            let trimmed = line.trimmingCharacters(in: .whitespaces)

            if treatAsMarkdown, (trimmed.hasPrefix("```") || trimmed.hasPrefix("~~~")) {
                let fence = String(trimmed.prefix(3))
                if !inCodeFence {
                    flushParagraphBuffer()
                    inCodeFence = true
                    codeFenceDelimiter = fence
                    codeLines = [line]
                } else if fence == codeFenceDelimiter {
                    codeLines.append(line)
                    let codeText = codeLines.joined(separator: "\n")
                    let idx = blocks.count
                    let key = makeStableKey(prefix: "code", text: codeText, usedKeys: &usedKeys)
                    blocks.append(
                        ReaderBlock(
                            stableKey: key,
                            index: idx,
                            kind: .code,
                            headingPath: currentHeadingPath(),
                            text: codeText,
                            excerpt: makeExcerpt(codeText),
                            contentFingerprint: shortHash(codeText)
                        )
                    )
                    inCodeFence = false
                    codeFenceDelimiter = ""
                    codeLines.removeAll(keepingCapacity: true)
                } else {
                    codeLines.append(line)
                }
                continue
            }

            if inCodeFence {
                codeLines.append(line)
                continue
            }

            if trimmed.isEmpty {
                flushParagraphBuffer()
                continue
            }

            if treatAsMarkdown, let heading = parseATXHeading(trimmed) {
                flushParagraphBuffer()
                while let last = headingStack.last, last.level >= heading.level {
                    headingStack.removeLast()
                }
                headingStack.append((heading.level, heading.title))

                let idx = blocks.count
                let key = makeStableKey(prefix: "h\(heading.level)", text: heading.title, usedKeys: &usedKeys)
                blocks.append(
                    ReaderBlock(
                        stableKey: key,
                        index: idx,
                        kind: .heading,
                        headingLevel: heading.level,
                        headingPath: currentHeadingPath(),
                        text: heading.title,
                        excerpt: makeExcerpt(heading.title),
                        contentFingerprint: shortHash(heading.title)
                    )
                )
                continue
            }

            buffer.append(line)
        }

        if inCodeFence, !codeLines.isEmpty {
            let codeText = codeLines.joined(separator: "\n")
            let idx = blocks.count
            let key = makeStableKey(prefix: "code", text: codeText, usedKeys: &usedKeys)
            blocks.append(
                ReaderBlock(
                    stableKey: key,
                    index: idx,
                    kind: .code,
                    headingPath: currentHeadingPath(),
                    text: codeText,
                    excerpt: makeExcerpt(codeText),
                    contentFingerprint: shortHash(codeText)
                )
            )
        }

        flushParagraphBuffer()
        return blocks
    }

    private static func splitPDFPageIntoBlocks(_ pageText: String) -> [String] {
        guard !pageText.isEmpty else { return [] }
        let normalized = pageText
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
        return normalized
            .components(separatedBy: "\n\n")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }

    private static func parseATXHeading(_ line: String) -> (level: Int, title: String)? {
        var level = 0
        for ch in line {
            if ch == "#" {
                level += 1
            } else {
                break
            }
        }
        guard (1...6).contains(level) else { return nil }
        let rest = line.dropFirst(level)
        guard rest.first == " " || rest.first == "\t" else { return nil }
        let title = rest.trimmingCharacters(in: .whitespaces)
            .replacingOccurrences(of: #"\s+#+$"#, with: "", options: .regularExpression)
        guard !title.isEmpty else { return nil }
        return (level, title)
    }

    private static func isListBlock(_ text: String) -> Bool {
        let lines = text.components(separatedBy: "\n").map { $0.trimmingCharacters(in: .whitespaces) }
        guard let first = lines.first else { return false }
        return first.hasPrefix("- ")
            || first.hasPrefix("* ")
            || first.hasPrefix("+ ")
            || first.range(of: #"^\d+\.\s+"#, options: .regularExpression) != nil
    }

    private static func resolveTitle(explicit: String?, blocks: [ReaderBlock], fallback: String) -> String {
        if let explicit = explicit?.trimmingCharacters(in: .whitespacesAndNewlines), !explicit.isEmpty {
            return explicit
        }
        if let firstHeading = blocks.first(where: { $0.kind == .heading }) {
            return firstHeading.text
        }
        return fallback
    }

    private static func makeStableKey(prefix: String, text: String, usedKeys: inout [String: Int]) -> String {
        let base = "\(prefix)-\(shortHash(text))"
        let count = (usedKeys[base] ?? 0) + 1
        usedKeys[base] = count
        return count == 1 ? base : "\(base)-\(count)"
    }

    public static func makeExcerpt(_ text: String, maxLength: Int = 220) -> String {
        let collapsed = text
            .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard collapsed.count > maxLength else { return collapsed }
        let endIdx = collapsed.index(collapsed.startIndex, offsetBy: maxLength)
        return String(collapsed[..<endIdx]).trimmingCharacters(in: .whitespaces) + "..."
    }

    public static func sha256Hex(_ string: String) -> String {
        sha256Hex(Data(string.utf8))
    }

    public static func sha256Hex(_ data: Data) -> String {
        let digest = SHA256.hash(data: data)
        return digest.map { String(format: "%02x", $0) }.joined()
    }

    private static func shortHash(_ text: String) -> String {
        let normalized = text
            .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return String(sha256Hex(normalized).prefix(8))
    }
}
