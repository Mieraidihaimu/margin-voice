import MarginVoiceCore
import SwiftUI

public struct ReadingParagraphCanvas: View {
    private let session: ReadingActiveSession
    private let chunksByBlock: [String: [TextChunk]]
    @ObservedObject private var pacerEngine: ReadingPacerEngine

    public init(session: ReadingActiveSession, pacerEngine: ReadingPacerEngine) {
        self.session = session
        self.pacerEngine = pacerEngine
        self.chunksByBlock = session.mode == .baselineFreeRead
            ? [:]
            : Dictionary(grouping: session.chunks, by: \.blockID)
    }

    public var body: some View {
        let activeChunk = session.mode == .baselineFreeRead ? nil : pacerEngine.currentChunk

        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 18) {
                    ForEach(session.blocks) { block in
                        let chunks = chunksByBlock[block.stableKey] ?? []
                        ReadingParagraph(
                            block: block,
                            chunks: chunks,
                            highlight: ParagraphHighlight(chunks: chunks, activeID: activeChunk?.id),
                            mode: session.mode
                        )
                        .equatable()
                        .id(block.stableKey)
                    }
                }
                #if os(macOS)
                .padding(.horizontal, 40)
                .padding(.vertical, 32)
                .frame(maxWidth: 740, alignment: .leading)
                .frame(maxWidth: .infinity)
                #else
                .padding(22)
                #endif
            }
            .onChange(of: activeChunk?.blockID) { _, blockID in
                if let blockID {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        proxy.scrollTo(blockID, anchor: .center)
                    }
                }
            }
        }
    }
}

private enum ParagraphHighlight: Equatable {
    case none
    case upcoming
    case current(Int)
    case passed

    init(chunks: [TextChunk], activeID: Int?) {
        guard let activeID, let first = chunks.first, let last = chunks.last else {
            self = .none
            return
        }
        if activeID < first.id {
            self = .upcoming
        } else if activeID > last.id {
            self = .passed
        } else {
            self = .current(activeID)
        }
    }
}

private struct ReadingParagraph: View, Equatable {
    let block: ReaderBlock
    let chunks: [TextChunk]
    let highlight: ParagraphHighlight
    let mode: ReadingMode

    var body: some View {
        let text = chunks.isEmpty ? Text(block.text) : Text(attributedText)
        #if os(macOS)
        text.font(block.kind == .heading ? .title2.bold() : .system(size: 19))
            .lineSpacing(7)
        #else
        text.font(block.kind == .heading ? .title3.bold() : .system(size: 18))
            .lineSpacing(7)
        #endif
    }

    private var attributedText: AttributedString {
        var result = AttributedString()
        for (index, chunk) in chunks.enumerated() {
            var segment = AttributedString(index == 0 ? chunk.text : " " + chunk.text)
            switch highlight {
            case .current(let activeID) where chunk.id == activeID:
                #if os(macOS)
                segment.backgroundColor = Color.teal.opacity(0.24)
                #else
                segment.backgroundColor = Color.teal.opacity(0.26)
                #endif
                segment.foregroundColor = .primary
            case .current(let activeID) where chunk.id < activeID:
                segment.foregroundColor = Color.primary.opacity(0.42)
            case .passed:
                segment.foregroundColor = Color.primary.opacity(0.42)
            case .current, .upcoming:
                segment.foregroundColor = mode == .skimSprint && !chunk.isSkimAnchor
                    ? Color.primary.opacity(0.32)
                    : .primary
            case .none:
                break
            }
            result.append(segment)
        }
        return result
    }
}
