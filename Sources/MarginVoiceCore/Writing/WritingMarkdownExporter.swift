import Foundation

public enum WritingMarkdownExporter {
    public static func suggestedFilename(for attempt: WritingAttempt, bite: WritingBite?) -> String {
        let stemSource = bite?.slug ?? attempt.biteId
        let stem = stemSource
            .lowercased()
            .replacingOccurrences(of: #"[^\w\-]+"#, with: "-", options: .regularExpression)
            .trimmingCharacters(in: CharacterSet(charactersIn: "-"))
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        let dateString = formatter.string(from: attempt.createdAt)
        return "writing-\(stem.isEmpty ? "drill" : stem)-\(dateString).md"
    }

    public static func export(
        attempt: WritingAttempt,
        bite: WritingBite?,
        drill: WritingDrill?,
        exportedAt: Date = Date()
    ) -> String {
        let iso = ISO8601DateFormatter()
        iso.formatOptions = [.withInternetDateTime]

        let biteTitle = bite?.title ?? attempt.biteId
        let pillarTitle = bite?.pillar.displayName ?? "Writing Practice"
        let percent = Int((attempt.rubricScore * 100).rounded())

        var lines: [String] = []
        lines.append("---")
        lines.append("date: \(iso.string(from: attempt.createdAt))")
        lines.append("exported: \(iso.string(from: exportedAt))")
        lines.append("framework: \"\(biteTitle)\"")
        lines.append("pillar: \"\(pillarTitle)\"")
        lines.append("input_mode: \"\(attempt.inputMode.rawValue)\"")
        lines.append("duration_seconds: \(Int(attempt.durationSeconds.rounded()))")
        lines.append("rubric_score: \(String(format: "%.2f", attempt.rubricScore))")
        lines.append("confidence: \"\(attempt.confidence.title)\"")
        lines.append("---")
        lines.append("")
        lines.append("# \(biteTitle) — Practice Drill")
        lines.append("")
        lines.append("- **Pillar:** \(pillarTitle)")
        lines.append("- **Mode:** \(attempt.inputMode.displayName) (\(Int(attempt.durationSeconds.rounded()))s)")
        lines.append("- **Rubric Score:** \(percent)% · **Readiness:** \(attempt.confidence.title)")
        if let drill {
            lines.append("- **Audience:** \(drill.audience)")
        }
        lines.append("")

        if let drill {
            lines.append("## Drill Prompt: \(drill.title)")
            lines.append("")
            for line in drill.prompt.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline) {
                lines.append("> \(line)")
            }
            lines.append("")
        }

        lines.append("## Response")
        lines.append("")
        lines.append(attempt.transcript.isEmpty ? "_No transcript recorded._" : attempt.transcript)
        lines.append("")

        if let criteria = bite?.rubricCriteria, !criteria.isEmpty {
            let results = attempt.rubricResults
            lines.append("## Rubric Self-Audit")
            lines.append("")
            for item in criteria {
                let mark = results[item.id] == true ? "x" : " "
                lines.append("- [\(mark)] \(item.question)")
            }
            lines.append("")
        }

        if let note = attempt.reflectionNote?.trimmingCharacters(in: .whitespacesAndNewlines), !note.isEmpty {
            lines.append("## Micro-Reflection")
            lines.append("")
            lines.append(note)
            lines.append("")
        }

        return lines.joined(separator: "\n")
    }
}
