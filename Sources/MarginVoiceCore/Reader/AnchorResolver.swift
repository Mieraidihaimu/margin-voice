import Foundation

public struct AnchorResolver: Sendable {
    public init() {}

    public func resolveActiveBlock(
        blocks: [ReaderBlock],
        selectedBlockKey: String?,
        visibleBlockKeys: [String]
    ) -> ReaderBlock? {
        if let selectedBlockKey,
           let selected = blocks.first(where: { $0.stableKey == selectedBlockKey }) {
            return selected
        }

        if !visibleBlockKeys.isEmpty {
            let visibleSet = Set(visibleBlockKeys)
            if let firstVisible = blocks.first(where: { visibleSet.contains($0.stableKey) }) {
                return firstVisible
            }
        }

        return blocks.first(where: { $0.kind != .heading }) ?? blocks.first
    }

    public func matchAnchorToBlock(anchor: AnchorRecord, in blocks: [ReaderBlock]) -> ReaderBlock? {
        if let exact = blocks.first(where: { $0.stableKey == anchor.stableKey }) {
            return exact
        }
        if blocks.indices.contains(anchor.blockIndex) {
            return blocks[anchor.blockIndex]
        }
        return blocks.first(where: { $0.excerpt == anchor.excerpt })
    }
}
