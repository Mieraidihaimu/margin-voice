import Foundation
import GRDB

public enum JournalMarkdownExporter {
    public static func suggestedFilename(exportedAt: Date = Date()) -> String {
        let day = exportedAt.formatted(.iso8601.year().month().day().dateSeparator(.dash))
        return "marginvoice-journal-\(day).md"
    }

    public static func export(databaseManager: DatabaseManager, exportedAt: Date = Date()) throws -> String {
        let snapshot = try databaseManager.dbQueue.read { db in
            try Snapshot(
                sessions: ThinkingSession.fetchAll(db),
                takesBySession: Dictionary(
                    grouping: VoiceTake.order(Column("stepIndex"), Column("createdAt"), Column("id")).fetchAll(db),
                    by: \.sessionId
                ),
                writingAttempts: WritingAttempt.fetchAll(db),
                readingAttempts: ReadingAttempt.fetchAll(db),
                importedPassages: ReadingPassageRecord.fetchAll(db).map { $0.toPassage() },
                writingMastery: WritingMastery.order(Column("bite_id")).fetchAll(db),
                readingProfiles: ReadingProfile.order(Column("mode")).fetchAll(db)
            )
        }

        let summaries = snapshot.sessions.map { session in
            let takes = snapshot.takesBySession[session.id, default: []]
            return SessionTimelineSummary(
                session: session,
                takeCount: takes.count,
                totalDurationSeconds: takes.reduce(0) { $0 + $1.durationSeconds },
                takeawayPreview: takes.last?.editedTranscript
            )
        }
        let entries = JournalFeed.build(
            sessions: summaries,
            writingAttempts: snapshot.writingAttempts,
            readingAttempts: snapshot.readingAttempts,
            readingPassages: snapshot.importedPassages
        )
        let progress = JournalFeed.summarize(
            sessions: summaries,
            writingAttempts: snapshot.writingAttempts,
            readingAttempts: snapshot.readingAttempts
        )

        var lines = [
            "# MarginVoice Journal",
            "",
            "Exported \(dateAndTime(exportedAt))",
            "",
            "## Progress",
            "",
            "- **Decompress** · \(progress.decompressCount) reflections"
                + " · \(snapshot.sessions.filter(\.isCompleted).count) completed"
        ]
        if progress.checkedInCount > 0 {
            lines.append("  - Calmer or clearer in \(progress.positiveShiftCount) of \(progress.checkedInCount) check-ins")
        }
        lines.append("- **Articulate** · \(progress.articulateCount) drills")
        if progress.articulateCount > 0 {
            lines.append("  - Average rubric score \(progress.averageRubricPercent)%")
        }
        lines.append("- **Read** · \(progress.readCount) drills")
        if progress.readCount > 0 {
            let averageComprehension = snapshot.readingAttempts.map(\.comprehensionScore).reduce(0, +)
                / Double(progress.readCount)
            lines.append("  - Average comprehension \(percent(averageComprehension)) · Best \(progress.bestEffectiveWPM) effective WPM")
        }

        if !snapshot.writingMastery.isEmpty {
            lines.append(contentsOf: ["", "### Writing mastery", ""])
            for mastery in snapshot.writingMastery {
                let title = WritingCatalog.bite(withId: mastery.biteId)?.title ?? mastery.biteId
                var line = "- **\(inline(title))** · \(mastery.tierLabel) · \(mastery.attemptsCount) attempts"
                    + " · Latest rubric score \(percent(mastery.lastRubricScore))"
                if let nextReview = mastery.nextReviewAt {
                    line += " · Next review \(nextReview.formatted(date: .abbreviated, time: .omitted))"
                }
                lines.append(line)
            }
        }

        if !snapshot.readingProfiles.isEmpty {
            lines.append(contentsOf: ["", "### Reading profiles", ""])
            for profile in snapshot.readingProfiles {
                let speed = if profile.mode.usesAdaptiveSpeed {
                    "Target \(profile.currentTargetWPM) WPM · Pass streak \(profile.consecutivePassStreak)"
                } else {
                    profile.baselineWPM.map { "Measured baseline \(rounded($0)) WPM" } ?? "Baseline pending"
                }
                lines.append("- **\(profile.mode.displayName)** · \(speed)")
            }
        }

        lines.append(contentsOf: ["", "## Journal entries", ""])
        if entries.isEmpty {
            lines.append(contentsOf: ["_No saved journal entries._", ""])
        }
        for entry in entries {
            switch entry.kind {
            case .decompress(let summary):
                lines.append(contentsOf: reflection(summary, takes: snapshot.takesBySession[summary.id, default: []]))
            case .articulate(let attempt, let bite, let drill):
                lines.append(contentsOf: writing(attempt, bite: bite, drill: drill))
            case .read(let attempt, let passageTitle):
                lines.append(contentsOf: reading(attempt, passageTitle: passageTitle))
            }
        }
        return lines.joined(separator: "\n")
    }

    private struct Snapshot {
        let sessions: [ThinkingSession]
        let takesBySession: [String: [VoiceTake]]
        let writingAttempts: [WritingAttempt]
        let readingAttempts: [ReadingAttempt]
        let importedPassages: [ReadingPassage]
        let writingMastery: [WritingMastery]
        let readingProfiles: [ReadingProfile]
    }

    private static func reflection(_ summary: SessionTimelineSummary, takes: [VoiceTake]) -> [String] {
        let session = summary.session
        let style = session.category.checkInStyle
        let status = session.isCompleted ? "Completed" : "In progress"
        var lines = [
            "### Decompress · \(inline(session.title))",
            "",
            "- \(dateAndTime(session.createdAt)) · \(status)",
            "- **Framework** · \(inline(session.frameworkName)) (\(session.category.displayName))"
        ]
        if let pre = session.intensityPre {
            lines.append("- **\(style.metricName) before** · \(pre)/10")
        }
        if let post = session.intensityPost {
            lines.append("- **\(style.metricName) after** · \(post)/10")
        }
        lines.append("")

        for take in takes {
            lines.append(contentsOf: ["#### \(inline(take.stepTitle)) · \(inline(take.roleBadge))", ""])
            if let prompt = take.promptQuestion, !prompt.isEmpty {
                lines.append(contentsOf: ["_\(inline(prompt))_", ""])
            }
            appendQuote(take.editedTranscript, to: &lines)
        }
        return lines
    }

    private static func writing(_ attempt: WritingAttempt, bite: WritingBite?, drill: WritingDrill?) -> [String] {
        var lines = [
            "### Articulate · \(inline(bite?.title ?? attempt.biteId))",
            "",
            "- \(dateAndTime(attempt.createdAt)) · \(attempt.inputMode.displayName) · \(rounded(attempt.durationSeconds)) s",
            "- **Rubric score** · \(percent(attempt.rubricScore)) · **Readiness** · \(attempt.confidence.title)"
        ]
        if let drill {
            lines.append("- **Drill** · \(inline(drill.title))")
        }
        lines.append("")
        if let drill {
            lines.append(contentsOf: ["#### Prompt", ""])
            appendQuote(drill.prompt, to: &lines)
        }
        if !attempt.transcript.isEmpty {
            lines.append(contentsOf: ["#### Response", ""])
            appendQuote(attempt.transcript, to: &lines)
        }
        let results = attempt.rubricResults
        if !results.isEmpty {
            let criteria = bite?.rubricCriteria ?? []
            let knownIDs = criteria.map(\.id)
            let unknownIDs = results.keys.filter { !knownIDs.contains($0) }.sorted()
            lines.append(contentsOf: ["#### Rubric self-audit", ""])
            for criterion in criteria {
                let mark = results[criterion.id] == true ? "x" : " "
                lines.append("- [\(mark)] \(inline(criterion.question))")
            }
            for id in unknownIDs {
                let mark = results[id] == true ? "x" : " "
                lines.append("- [\(mark)] \(inline(id))")
            }
            lines.append("")
        }
        if let note = attempt.reflectionNote, !note.isEmpty {
            lines.append(contentsOf: ["#### Reflection", ""])
            appendQuote(note, to: &lines)
        }
        return lines
    }

    private static func reading(_ attempt: ReadingAttempt, passageTitle: String) -> [String] {
        var lines = [
            "### Read · \(inline(passageTitle))",
            "",
            "- \(dateAndTime(attempt.createdAt)) · \(attempt.mode.displayName) · \(rounded(attempt.readingDurationSec)) s",
            "- **Speed** · \(rounded(attempt.rawWPM)) WPM · \(rounded(attempt.effectiveWPM)) effective WPM",
            "- **Comprehension** · \(percent(attempt.comprehensionScore))"
        ]
        if attempt.mode.usesAdaptiveSpeed {
            lines.append("- **Target** · \(attempt.targetWPM) WPM · Chunk size \(attempt.chunkSize)")
        }
        let concepts = attempt.matchedConcepts
        if !concepts.isEmpty {
            lines.append("- **Matched concepts** · \(concepts.map(inline).joined(separator: ", "))")
        }
        lines.append("")
        if let recap = attempt.oralTranscript, !recap.isEmpty {
            lines.append(contentsOf: ["#### Recap", ""])
            appendQuote(recap, to: &lines)
        }
        return lines
    }

    private static func appendQuote(_ text: String, to lines: inout [String]) {
        lines.append(contentsOf: text.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline).map {
            $0.isEmpty ? ">" : "> \($0)"
        })
        lines.append("")
    }

    private static func inline(_ text: String) -> String {
        text.split(whereSeparator: \.isNewline).joined(separator: " ")
            .replacingOccurrences(of: #"([\\`*_\[\]<>#&])"#, with: #"\\$1"#, options: .regularExpression)
    }

    private static func dateAndTime(_ date: Date) -> String {
        date.formatted(date: .abbreviated, time: .shortened)
    }

    private static func percent(_ fraction: Double) -> String {
        "\(rounded(fraction * 100))%"
    }

    private static func rounded(_ number: Double) -> String {
        number.formatted(.number.precision(.fractionLength(0)).grouping(.never))
    }
}
