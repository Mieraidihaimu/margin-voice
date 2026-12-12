import Foundation

public enum JournalEntryFilter: String, CaseIterable, Identifiable, Sendable {
    case all
    case decompress
    case articulate
    case read

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .all: return "All"
        case .decompress: return "Decompress"
        case .articulate: return "Articulate"
        case .read: return "Read"
        }
    }

    public var systemImage: String {
        switch self {
        case .all: return "square.grid.2x2"
        case .decompress: return "wind"
        case .articulate: return "text.alignleft"
        case .read: return "book"
        }
    }
}

public enum JournalEntryKind: Sendable {
    case decompress(SessionTimelineSummary)
    case articulate(WritingAttempt, bite: WritingBite?, drill: WritingDrill?)
    case read(ReadingAttempt, passageTitle: String)
}

public struct JournalEntry: Identifiable, Hashable, Sendable {
    public let id: String
    public let createdAt: Date
    public let kind: JournalEntryKind

    public var filter: JournalEntryFilter {
        switch kind {
        case .decompress: return .decompress
        case .articulate: return .articulate
        case .read: return .read
        }
    }

    public static func == (lhs: JournalEntry, rhs: JournalEntry) -> Bool {
        lhs.id == rhs.id
    }

    public func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }

    public var decompressSummary: SessionTimelineSummary? {
        if case .decompress(let summary) = kind { return summary }
        return nil
    }

    public var writingAttempt: WritingAttempt? {
        if case .articulate(let attempt, _, _) = kind { return attempt }
        return nil
    }

    public var readingAttempt: ReadingAttempt? {
        if case .read(let attempt, _) = kind { return attempt }
        return nil
    }
}

public struct JournalMonthGroup: Identifiable, Sendable {
    public let monthTitle: String
    public let entries: [JournalEntry]

    public var id: String { monthTitle }
}

public struct JournalInsightsSummary: Sendable {
    public let decompressCount: Int
    public let checkedInCount: Int
    public let positiveShiftCount: Int
    public let articulateCount: Int
    public let averageRubricPercent: Int
    public let readCount: Int
    public let bestEffectiveWPM: Int

    public init(
        decompressCount: Int,
        checkedInCount: Int,
        positiveShiftCount: Int,
        articulateCount: Int,
        averageRubricPercent: Int,
        readCount: Int,
        bestEffectiveWPM: Int
    ) {
        self.decompressCount = decompressCount
        self.checkedInCount = checkedInCount
        self.positiveShiftCount = positiveShiftCount
        self.articulateCount = articulateCount
        self.averageRubricPercent = averageRubricPercent
        self.readCount = readCount
        self.bestEffectiveWPM = bestEffectiveWPM
    }
}

public enum JournalFeed {
    public static func build(
        sessions: [SessionTimelineSummary],
        writingAttempts: [WritingAttempt],
        readingAttempts: [ReadingAttempt],
        readingPassages: [ReadingPassage],
        filter: JournalEntryFilter = .all,
        decompressCategory: FrameworkCategory? = nil,
        highShiftOnly: Bool = false
    ) -> [JournalEntry] {
        var entries: [JournalEntry] = []

        if filter == .all || filter == .decompress {
            let filteredSessions = sessions.filter { summary in
                if let decompressCategory, summary.session.category != decompressCategory {
                    return false
                }
                if highShiftOnly {
                    guard let pre = summary.session.intensityPre,
                          let post = summary.session.intensityPost else {
                        return false
                    }
                    let delta = post - pre
                    return summary.session.category.checkInStyle.isSignificantShift(delta: delta)
                }
                return true
            }
            entries.append(contentsOf: filteredSessions.map { summary in
                JournalEntry(
                    id: "decompress-\(summary.session.id)",
                    createdAt: summary.session.createdAt,
                    kind: .decompress(summary)
                )
            })
        }

        if (filter == .all || filter == .articulate) && decompressCategory == nil && !highShiftOnly {
            for attempt in writingAttempts {
                let bite = WritingCatalog.bite(withId: attempt.biteId)
                let drill = bite?.drills.first { $0.id == attempt.drillId }
                entries.append(
                    JournalEntry(
                        id: "articulate-\(attempt.id)",
                        createdAt: attempt.createdAt,
                        kind: .articulate(attempt, bite: bite, drill: drill)
                    )
                )
            }
        }

        if (filter == .all || filter == .read) && decompressCategory == nil && !highShiftOnly {
            let passageById = Dictionary(uniqueKeysWithValues: readingPassages.map { ($0.id, $0) })
            for attempt in readingAttempts {
                let title = passageById[attempt.passageID]?.title
                    ?? ReadingCatalog.passage(id: attempt.passageID)?.title
                    ?? "Reading Drill"
                entries.append(
                    JournalEntry(
                        id: "read-\(attempt.id)",
                        createdAt: attempt.createdAt,
                        kind: .read(attempt, passageTitle: title)
                    )
                )
            }
        }

        return entries.sorted { $0.createdAt > $1.createdAt }
    }

    public static func groupByMonth(_ entries: [JournalEntry], locale: Locale = .current) -> [JournalMonthGroup] {
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.dateFormat = "LLLL yyyy"
        var groups: [(String, [JournalEntry])] = []
        for entry in entries {
            let key = formatter.string(from: entry.createdAt).uppercased()
            if let lastIdx = groups.indices.last, groups[lastIdx].0 == key {
                groups[lastIdx].1.append(entry)
            } else {
                groups.append((key, [entry]))
            }
        }
        return groups.map { JournalMonthGroup(monthTitle: $0.0, entries: $0.1) }
    }

    public static func summarize(
        sessions: [SessionTimelineSummary],
        writingAttempts: [WritingAttempt],
        readingAttempts: [ReadingAttempt]
    ) -> JournalInsightsSummary {
        let checkedIn = sessions.map(\.session).filter { $0.intensityPre != nil && $0.intensityPost != nil }
        let positive = checkedIn.filter { session in
            guard let pre = session.intensityPre, let post = session.intensityPost else { return false }
            return session.category.checkInStyle.isPositiveShift(pre: pre, post: post)
        }
        let avgRubric: Int = if writingAttempts.isEmpty {
            0
        } else {
            Int(((writingAttempts.map(\.rubricScore).reduce(0, +) / Double(writingAttempts.count)) * 100).rounded())
        }
        let bestEWPM = Int((readingAttempts.map(\.effectiveWPM).max() ?? 0).rounded())

        return JournalInsightsSummary(
            decompressCount: sessions.count,
            checkedInCount: checkedIn.count,
            positiveShiftCount: positive.count,
            articulateCount: writingAttempts.count,
            averageRubricPercent: avgRubric,
            readCount: readingAttempts.count,
            bestEffectiveWPM: bestEWPM
        )
    }
}
