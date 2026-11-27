import Foundation

public enum MarkdownExporter {
    public static func suggestedFilename(for document: DocumentRecord) -> String {
        let baseName: String
        if let filePath = document.filePath {
            baseName = URL(fileURLWithPath: filePath).deletingPathExtension().lastPathComponent
        } else {
            baseName = document.title
        }
        let sanitized = baseName
            .replacingOccurrences(of: #"[^\w\s\-]+"#, with: "", options: .regularExpression)
            .replacingOccurrences(of: #"\s+"#, with: "-", options: .regularExpression)
            .trimmingCharacters(in: CharacterSet(charactersIn: "-"))
        let stem = sanitized.isEmpty ? "marginvoice" : sanitized
        return "\(stem)-notes.md"
    }

    public static func export(
        document: DocumentRecord,
        anchoredNotes: [AnchoredNote],
        exportedAt: Date = Date()
    ) -> String {
        var lines: [String] = []
        lines.append("# Marginalia: \(document.title)")
        lines.append("")

        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]

        if let path = document.filePath {
            lines.append("- **Source:** `\(path)`")
        } else {
            lines.append("- **Source:** \(document.sourceKind.rawValue.capitalized)")
        }
        lines.append("- **Exported:** \(formatter.string(from: exportedAt))")
        lines.append("- **Notes:** \(anchoredNotes.count)")
        lines.append("")

        guard !anchoredNotes.isEmpty else {
            lines.append("_No voice marginalia recorded for this document yet._")
            lines.append("")
            return lines.joined(separator: "\n")
        }

        // Group notes by headingPath preserving document order.
        var sectionOrder: [String] = []
        var notesBySection: [String: [AnchoredNote]] = [:]

        let sorted = anchoredNotes.sorted {
            if $0.anchor.blockIndex != $1.anchor.blockIndex {
                return $0.anchor.blockIndex < $1.anchor.blockIndex
            }
            return $0.note.createdAt < $1.note.createdAt
        }

        for item in sorted {
            let sectionKey = item.anchor.headingPath.isEmpty ? "Document Notes" : item.anchor.headingPath
            if notesBySection[sectionKey] == nil {
                sectionOrder.append(sectionKey)
                notesBySection[sectionKey] = []
            }
            notesBySection[sectionKey]?.append(item)
        }

        let timeFormatter = DateFormatter()
        timeFormatter.dateStyle = .medium
        timeFormatter.timeStyle = .short

        for section in sectionOrder {
            lines.append("## \(section)")
            lines.append("")

            // Group by anchor within each section so multiple notes on one paragraph stay together.
            let sectionNotes = notesBySection[section] ?? []
            var anchorOrder: [String] = []
            var notesByAnchor: [String: [AnchoredNote]] = [:]

            for item in sectionNotes {
                if notesByAnchor[item.anchor.id] == nil {
                    anchorOrder.append(item.anchor.id)
                    notesByAnchor[item.anchor.id] = []
                }
                notesByAnchor[item.anchor.id]?.append(item)
            }

            for anchorId in anchorOrder {
                guard let group = notesByAnchor[anchorId], let anchor = group.first?.anchor else { continue }
                let locationLabel: String
                if let page = anchor.pageNumber {
                    locationLabel = "Page \(page) · Block \(anchor.blockIndex + 1)"
                } else {
                    locationLabel = "Paragraph \(anchor.blockIndex + 1)"
                }

                lines.append("### \(locationLabel)")
                lines.append("")
                for excerptLine in anchor.excerpt.components(separatedBy: "\n") {
                    lines.append("> \(excerptLine)")
                }
                lines.append("")

                for item in group {
                    let timestamp = timeFormatter.string(from: item.note.createdAt)
                    lines.append("- **[\(timestamp)]** \(item.note.transcript)")
                }
                lines.append("")
            }
        }

        return lines.joined(separator: "\n")
    }
}
