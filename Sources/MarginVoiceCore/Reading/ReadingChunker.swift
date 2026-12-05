import CryptoKit
import Foundation
import NaturalLanguage

public enum ReadingChunker {
    private static let clauseStarters: Set<String> = [
        "and", "but", "or", "yet", "so", "for", "nor",
        "because", "although", "though", "while", "since", "unless", "until", "when", "where",
        "if", "that", "which", "who", "whom", "whose",
        "in", "on", "at", "by", "for", "with", "from", "to", "into", "onto", "through", "during", "before", "after", "about", "between", "without"
    ]

    private static let stopLemmas: Set<String> = [
        "be", "have", "do", "say", "get", "make", "go", "know", "take", "see", "come", "think",
        "use", "find", "give", "tell", "work", "may", "can", "will", "would", "could", "should",
        "must", "also", "more", "most", "other", "some", "such", "than", "then", "there", "these",
        "they", "this", "those", "very", "what", "when", "where", "which", "while", "who", "with",
        "need", "want", "seem", "feel", "become", "leave", "keep", "let", "begin", "show", "hear",
        "way", "thing", "time", "year", "people", "man", "day", "part", "example", "case"
    ]

    private static let leadingPhraseWords: Set<String> = [
        "the", "a", "an", "this", "that", "these", "those",
        "my", "your", "his", "her", "its", "our", "their",
        "each", "every", "some", "any", "no", "such",
        "in", "on", "at", "by", "for", "of", "with", "from", "to",
        "into", "onto", "through", "during", "before", "after", "about",
        "between", "among", "across", "under", "over", "without", "within",
        "and", "but", "or", "yet", "so", "nor",
        "because", "although", "though", "while", "since", "unless", "until", "when", "where",
        "if", "which", "who", "whom", "whose"
    ]

    public static func chunk(
        markdown: String,
        title: String? = nil,
        chunkSize: Int = 3,
        strategy: ChunkingStrategy = .semantic,
        collapseCodeBlocks: Bool = true
    ) -> [TextChunk] {
        let parsed = DocumentParser.parseText(markdown, title: title, sourceKind: .markdown)
        return chunk(
            document: parsed,
            chunkSize: chunkSize,
            strategy: strategy,
            collapseCodeBlocks: collapseCodeBlocks
        )
    }

    public static func chunk(
        document: ParsedDocument,
        chunkSize: Int = 3,
        strategy: ChunkingStrategy = .semantic,
        collapseCodeBlocks: Bool = true
    ) -> [TextChunk] {
        let clampedSize = max(1, min(4, chunkSize))
        var chunks: [TextChunk] = []
        var nextChunkID = 0
        var sentenceCounter = 0

        for block in document.blocks {
            if block.kind == .code {
                if collapseCodeBlocks {
                    let placeholder = "[Visual/Code Block — tap to inspect]"
                    chunks.append(
                        TextChunk(
                            id: nextChunkID,
                            text: placeholder,
                            wordCount: 1,
                            pauseMultiplier: 1.8,
                            orpIndex: optimalRecognitionPointIndex(for: placeholder),
                            blockID: block.stableKey,
                            sentenceIndex: sentenceCounter,
                            isVisualBlockPause: true,
                            isSkimAnchor: false
                        )
                    )
                    nextChunkID += 1
                    sentenceCounter += 1
                }
                continue
            }

            let trimmed = block.text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { continue }

            let sentences = splitSentences(trimmed)
            guard !sentences.isEmpty else { continue }

            for (sOffset, sentence) in sentences.enumerated() {
                let isLastSentenceInBlock = (sOffset == sentences.count - 1)
                let isSkimAnchor = (block.kind == .heading) || sOffset == 0 || isLastSentenceInBlock
                let words = tokenizeWords(sentence)
                guard !words.isEmpty else { continue }

                let grouped: [[String]]
                switch strategy {
                case .semantic:
                    grouped = groupWordsSemantically(words, maxChunkSize: clampedSize)
                case .fixed:
                    grouped = groupWordsFixed(words, maxChunkSize: clampedSize)
                }

                for (gIdx, phraseWords) in grouped.enumerated() {
                    let isLastPhraseInSentence = (gIdx == grouped.count - 1)
                    let phraseText = phraseWords.joined(separator: " ")
                    let multiplier = pauseMultiplier(
                        phraseText: phraseText,
                        isEndOfBlock: isLastSentenceInBlock && isLastPhraseInSentence,
                        isEndOfSentence: isLastPhraseInSentence
                    )

                    chunks.append(
                        TextChunk(
                            id: nextChunkID,
                            text: phraseText,
                            wordCount: phraseWords.count,
                            pauseMultiplier: multiplier,
                            orpIndex: optimalRecognitionPointIndex(for: phraseText),
                            blockID: block.stableKey,
                            sentenceIndex: sentenceCounter,
                            isVisualBlockPause: false,
                            isSkimAnchor: isSkimAnchor
                        )
                    )
                    nextChunkID += 1
                }

                sentenceCounter += 1
            }
        }

        return chunks
    }

    public static func splitSentences(_ text: String) -> [String] {
        let tokenizer = NLTokenizer(unit: .sentence)
        tokenizer.string = text
        var results: [String] = []
        tokenizer.enumerateTokens(in: text.startIndex..<text.endIndex) { range, _ in
            let s = text[range].trimmingCharacters(in: .whitespacesAndNewlines)
            if !s.isEmpty {
                results.append(s)
            }
            return true
        }
        if results.isEmpty {
            let fallback = text.trimmingCharacters(in: .whitespacesAndNewlines)
            return fallback.isEmpty ? [] : [fallback]
        }
        return results
    }

    public static func optimalRecognitionPointIndex(for text: String) -> Int {
        let chars = Array(text)
        guard chars.count > 1 else { return 0 }

        // Compute ORP over core alphanumeric span so leading quotes/punctuation aren't highlighted
        let firstAlnum = chars.firstIndex(where: { $0.isLetter || $0.isNumber }) ?? 0
        let lastAlnum = chars.lastIndex(where: { $0.isLetter || $0.isNumber }) ?? (chars.count - 1)
        let coreLength = max(1, lastAlnum - firstAlnum + 1)

        let offset: Int
        switch coreLength {
        case 1:
            offset = 0
        case 2...5:
            offset = 1
        case 6...9:
            offset = 2
        case 10...13:
            offset = 3
        default:
            offset = min(4, Int((Double(coreLength) * 0.28).rounded(.down)))
        }
        return min(chars.count - 1, firstAlnum + offset)
    }

    public static func pauseMultiplier(
        phraseText: String,
        isEndOfBlock: Bool,
        isEndOfSentence: Bool
    ) -> Double {
        if isEndOfBlock {
            return 2.2
        }
        let trimmed = phraseText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let lastChar = trimmed.last else { return 1.0 }

        if isEndOfSentence || ".!?…".contains(lastChar) {
            return 1.8
        }
        if ",;:—–)".contains(lastChar) {
            return 1.4
        }
        return 1.0
    }

    public static func countWords(_ text: String) -> Int {
        tokenizeWords(text).count
    }

    public static func extractExpectedConcepts(from document: ParsedDocument, limit: Int = 10) -> [String] {
        var scores: [String: Double] = [:]
        let tagger = NLTagger(tagSchemes: [.lemma, .lexicalClass])

        for block in document.blocks where block.kind != .code {
            let weight: Double = (block.kind == .heading) ? 2.5 : 1.0
            let text = block.text
            tagger.string = text

            let options: NLTagger.Options = [.omitWhitespace, .omitPunctuation, .omitOther]
            tagger.enumerateTags(
                in: text.startIndex..<text.endIndex,
                unit: .word,
                scheme: .lexicalClass,
                options: options
            ) { lexicalTag, range in
                guard let lexicalTag else { return true }
                guard lexicalTag == .noun || lexicalTag == .verb || lexicalTag == .adjective else {
                    return true
                }

                let rawWord = String(text[range]).lowercased()
                guard rawWord.count >= 3 else { return true }

                let (lemmaTag, _) = tagger.tag(at: range.lowerBound, unit: .word, scheme: .lemma)
                let lemma = (lemmaTag?.rawValue ?? rawWord).lowercased()
                let cleaned = lemma.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
                guard cleaned.count >= 3, !stopLemmas.contains(cleaned) else {
                    return true
                }

                scores[cleaned, default: 0] += weight
                return true
            }
        }

        return scores
            .sorted { lhs, rhs in
                if lhs.value == rhs.value {
                    return lhs.key < rhs.key
                }
                return lhs.value > rhs.value
            }
            .prefix(max(1, limit))
            .map(\.key)
    }

    public static func makeImportedPassage(
        from document: ParsedDocument,
        source: PassageSource,
        difficulty: Int = 3
    ) -> ReadingPassage {
        let nonCodeMarkdown = document.blocks
            .map { block -> String in
                switch block.kind {
                case .heading:
                    let hashes = String(repeating: "#", count: max(1, min(3, block.headingLevel ?? 2)))
                    return "\(hashes) \(block.text)"
                case .code:
                    return "```\n\(block.text)\n```"
                case .blockquote:
                    return "> \(block.text)"
                case .listItem:
                    return "- \(block.text)"
                case .paragraph, .pdfPage:
                    return block.text
                }
            }
            .joined(separator: "\n\n")

        let finalMarkdown = (document.rawContent?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false)
            ? (document.rawContent ?? nonCodeMarkdown)
            : nonCodeMarkdown

        let wordCount = countWords(document.blocks.filter { $0.kind != .code }.map(\.text).joined(separator: " "))
        let concepts = extractExpectedConcepts(from: document, limit: 10)
        let id = "doc-\(String(document.contentHash.prefix(16)))"

        return ReadingPassage(
            id: id,
            title: document.title,
            source: source,
            difficulty: difficulty,
            wordCount: max(1, wordCount),
            bodyMarkdown: finalMarkdown,
            expectedConcepts: concepts,
            questions: [],
            category: source == .clipboard ? "Pasted" : "Imported"
        )
    }

    public static func splitIntoChaptersIfLong(
        _ passage: ReadingPassage,
        targetWords: Int = 400
    ) -> [PassageChapter] {
        let parsed = DocumentParser.parseText(passage.bodyMarkdown, title: passage.title, sourceKind: .markdown)
        let nonEmptyBlocks = parsed.blocks.filter {
            !$0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }

        guard passage.wordCount > targetWords + 120, nonEmptyBlocks.count > 1 else {
            return [
                PassageChapter(
                    id: "\(passage.id)#part-1",
                    index: 0,
                    title: passage.title,
                    bodyMarkdown: passage.bodyMarkdown,
                    wordCount: passage.wordCount,
                    expectedConcepts: passage.expectedConcepts
                )
            ]
        }

        var chapters: [PassageChapter] = []
        var bufferBlocks: [ReaderBlock] = []
        var bufferWords = 0

        func flushChapter() {
            guard !bufferBlocks.isEmpty else { return }
            let md = renderBlocksToMarkdown(bufferBlocks)
            let partDoc = DocumentParser.parseText(md, title: passage.title, sourceKind: .markdown)
            let concepts = extractExpectedConcepts(from: partDoc, limit: 8)
            let idx = chapters.count
            chapters.append(
                PassageChapter(
                    id: "\(passage.id)#part-\(idx + 1)",
                    index: idx,
                    title: "\(passage.title) · Part \(idx + 1)",
                    bodyMarkdown: md,
                    wordCount: max(1, bufferWords),
                    expectedConcepts: concepts.isEmpty ? passage.expectedConcepts : concepts
                )
            )
            bufferBlocks.removeAll()
            bufferWords = 0
        }

        for block in nonEmptyBlocks {
            let blockWords = (block.kind == .code) ? 0 : countWords(block.text)
            if !bufferBlocks.isEmpty && bufferWords + blockWords > targetWords && block.kind != .heading {
                flushChapter()
            }
            bufferBlocks.append(block)
            bufferWords += blockWords
        }
        flushChapter()

        return chapters.isEmpty ? [
            PassageChapter(
                id: "\(passage.id)#part-1",
                index: 0,
                title: passage.title,
                bodyMarkdown: passage.bodyMarkdown,
                wordCount: passage.wordCount,
                expectedConcepts: passage.expectedConcepts
            )
        ] : chapters
    }

    // MARK: - Private Helpers

    private static func tokenizeWords(_ text: String) -> [String] {
        text
            .split(whereSeparator: { $0.isWhitespace })
            .map(String.init)
    }

    private static func groupWordsFixed(_ words: [String], maxChunkSize: Int) -> [[String]] {
        guard maxChunkSize > 1 else {
            return words.map { [$0] }
        }

        var phrases: [[String]] = []
        var current: [String] = []

        for word in words {
            current.append(word)
            let endsWithPunctuation = word.last.map { ",;:—–.!?…)".contains($0) } ?? false
            if current.count >= maxChunkSize || endsWithPunctuation {
                phrases.append(current)
                current = []
            }
        }

        if !current.isEmpty {
            phrases.append(current)
        }

        return phrases
    }

    private static func groupWordsSemantically(_ words: [String], maxChunkSize: Int) -> [[String]] {
        guard maxChunkSize > 1 else {
            return words.map { [$0] }
        }

        let lexicalTags = tagLexicalClasses(for: words)
        var phrases: [[String]] = []
        var current: [String] = []
        var currentTags: [NLTag?] = []

        func flushAll() {
            guard !current.isEmpty else { return }
            phrases.append(current)
            current.removeAll(keepingCapacity: true)
            currentTags.removeAll(keepingCapacity: true)
        }

        func flushKeepingTrailingAnchorIfNeeded() {
            if current.count >= 2,
               let lastWord = current.last,
               let lastTag = currentTags.last,
               isPhraseAnchor(word: lastWord, tag: lastTag),
               !(lastWord.last.map { ",;:—–.!?…)".contains($0) } ?? false) {
                let emitted = Array(current.dropLast())
                phrases.append(emitted)
                current = [lastWord]
                currentTags = [lastTag]
            } else {
                flushAll()
            }
        }

        for (idx, word) in words.enumerated() {
            let tag = lexicalTags[idx]

            if !current.isEmpty {
                let prevWord = current[current.count - 1]
                let prevTag = currentTags[currentTags.count - 1]
                let prevIsAnchor = isPhraseAnchor(word: prevWord, tag: prevTag)

                if !prevIsAnchor && current.count >= 2 {
                    let startsPrepositionalOrClause = isClauseOrPrepBoundary(word: word, tag: tag)
                    let startsPredicateFromNounSubject = (prevTag == .noun) && (tag == .verb)
                    let startsDeterminerNounAfterVerb = (prevTag == .verb) && (tag == .determiner)

                    if startsPrepositionalOrClause || startsPredicateFromNounSubject || startsDeterminerNounAfterVerb {
                        flushAll()
                    }
                }

                if current.count >= maxChunkSize {
                    flushKeepingTrailingAnchorIfNeeded()
                }
            }

            current.append(word)
            currentTags.append(tag)

            let endsWithPunctuation = word.last.map { ",;:—–.!?…)".contains($0) } ?? false
            if endsWithPunctuation {
                flushAll()
            } else if current.count >= maxChunkSize {
                flushKeepingTrailingAnchorIfNeeded()
            }
        }

        flushAll()
        return phrases
    }

    private static func tagLexicalClasses(for words: [String]) -> [NLTag?] {
        let joined = words.joined(separator: " ")
        let tagger = NLTagger(tagSchemes: [.lexicalClass])
        tagger.string = joined

        var result: [NLTag?] = []
        result.reserveCapacity(words.count)
        var cursor = joined.startIndex

        for word in words {
            if let range = joined.range(of: word, range: cursor..<joined.endIndex) {
                let (tag, _) = tagger.tag(at: range.lowerBound, unit: .word, scheme: .lexicalClass)
                result.append(tag)
                cursor = range.upperBound
            } else {
                result.append(nil)
            }
        }
        return result
    }

    private static func isPhraseAnchor(word: String, tag: NLTag?) -> Bool {
        let lower = word.lowercased().trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        if leadingPhraseWords.contains(lower) {
            return true
        }
        return tag == .determiner || tag == .preposition || tag == .conjunction
    }

    private static func isClauseOrPrepBoundary(word: String, tag: NLTag?) -> Bool {
        let lower = word.lowercased().trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        if clauseStarters.contains(lower) {
            return true
        }
        return tag == .preposition || tag == .conjunction
    }

    private static func renderBlocksToMarkdown(_ blocks: [ReaderBlock]) -> String {
        blocks.map { block in
            switch block.kind {
            case .heading:
                let hashes = String(repeating: "#", count: max(1, min(3, block.headingLevel ?? 2)))
                return "\(hashes) \(block.text)"
            case .code:
                return "```\n\(block.text)\n```"
            case .blockquote:
                return "> \(block.text)"
            case .listItem:
                return "- \(block.text)"
            case .paragraph, .pdfPage:
                return block.text
            }
        }
        .joined(separator: "\n\n")
    }
}
