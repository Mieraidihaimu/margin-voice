import Foundation

public enum SessionMarkdownExporter {
    public static func suggestedFilename(for session: ThinkingSession) -> String {
        let baseName: String
        if session.category == .ideaExploration,
           !session.title.hasPrefix("\(session.frameworkName) · "),
           !session.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            baseName = session.title
        } else {
            baseName = session.frameworkName
        }

        let stem = baseName
            .lowercased()
            .replacingOccurrences(of: #"[^\w\s\-]+"#, with: "", options: .regularExpression)
            .replacingOccurrences(of: #"\s+"#, with: "-", options: .regularExpression)
            .trimmingCharacters(in: CharacterSet(charactersIn: "-"))
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "yyyy-MM-dd"
        let dateString = dateFormatter.string(from: session.createdAt)
        return "\(stem.isEmpty ? "session" : stem)-\(dateString).md"
    }

    public static func export(detail: SessionDetail, exportedAt: Date = Date()) -> String {
        let session = detail.session
        let framework = detail.framework
        let style = framework.category.checkInStyle
        let iso = ISO8601DateFormatter()
        iso.formatOptions = [.withInternetDateTime]

        let metricPrefix = style == .clarity ? "clarity" : "intensity"

        var lines: [String] = []
        lines.append("---")
        lines.append("date: \(iso.string(from: session.createdAt))")
        lines.append("exported: \(iso.string(from: exportedAt))")
        lines.append("framework: \"\(framework.name)\"")
        lines.append("category: \"\(framework.category.displayName)\"")
        lines.append("duration_seconds: \(Int(detail.totalDuration.rounded()))")
        if let pre = session.intensityPre {
            lines.append("\(metricPrefix)_pre: \(pre)")
        }
        if let post = session.intensityPost {
            lines.append("\(metricPrefix)_post: \(post)")
        }
        if let delta = session.intensityDelta {
            lines.append("\(metricPrefix)_delta: \(delta)")
        }
        lines.append("---")
        lines.append("")
        lines.append("# \(session.title)")
        lines.append("")
        lines.append("- **Framework:** \(framework.name) (\(framework.category.displayName))")
        if let pre = session.intensityPre, let post = session.intensityPost {
            let delta = post - pre
            let sign = delta > 0 ? "+" : ""
            lines.append("- **\(style.exportShiftLabel):** \(pre)/10 → \(post)/10 (\(sign)\(delta))")
        } else if let pre = session.intensityPre {
            lines.append("- **\(style.exportInitialLabel):** \(pre)/10")
        }
        lines.append("")

        if let lastTake = detail.takes.last {
            lines.append("> **\(style.exportTakeawayLabel) (\(lastTake.stepTitle)):** \(lastTake.editedTranscript)")
            lines.append("")
        }

        let timeFmt = DateFormatter()
        timeFmt.timeStyle = .short

        for step in framework.steps {
            let stepTakes = detail.takes(forStepId: step.id)
            lines.append("## \(step.stepNumber). \(step.title) (\(step.roleBadge))")
            lines.append("")
            for question in step.explorationQuestions {
                lines.append("_• \(question)_")
            }
            lines.append("")

            if stepTakes.isEmpty {
                lines.append("_No voice entry recorded for this step._")
                lines.append("")
            } else {
                for take in stepTakes {
                    let prefix = "[\(timeFmt.string(from: take.createdAt))]"
                    if let promptQ = take.promptQuestion, !promptQ.isEmpty {
                        lines.append("- **\(prefix)** *(Prompt: \(promptQ))* \(take.editedTranscript)")
                    } else {
                        lines.append("- **\(prefix)** \(take.editedTranscript)")
                    }
                }
                lines.append("")
            }
        }

        return lines.joined(separator: "\n")
    }
}
