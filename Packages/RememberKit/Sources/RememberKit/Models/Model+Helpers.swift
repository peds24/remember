import Foundation

public extension Book {
    var unit: ProgressUnit { ProgressUnit(rawString: progressUnit) }

    /// Page count or chapter count, whichever the book is tracked by.
    var total: Int? {
        switch unit {
        case .chapter: chapterCount
        default: pageCount
        }
    }

    var openReading: Reading? { (readings ?? []).first { $0.endedAt == nil } }

    var latestReading: Reading? { (readings ?? []).max { $0.startedAt < $1.startedAt } }

    var isCurrent: Bool { latestReading.map { $0.endedAt == nil } ?? false }

    var allEntriesByDate: [Entry] {
        (readings ?? []).flatMap { $0.entries ?? [] }.sorted { $0.createdAt < $1.createdAt }
    }

    /// The newest entry's date, or when the book was added if it has no entries.
    var latestActivity: Date { allEntriesByDate.last?.createdAt ?? addedAt }

    var hasProgress: Bool { allEntriesByDate.contains { $0.progressValue != nil } }

    var formatValue: BookFormat { BookFormat(rawString: format) }

    var isSeries: Bool { formatValue == .series }

    /// Series and collected editions get the comic icon.
    var isComic: Bool { isSeries || formatValue == .collected }

    /// The saved issue list, or nil when there's none or it can't be read.
    var issues: IssueList? { issueList.flatMap { try? IssueList(data: $0) } }

    /// Entries that aren't marks, oldest first, across all readings. Back and
    /// forward and `remember` step through these.
    var navigableEntries: [Entry] { allEntriesByDate.filter { !$0.isMark } }

    /// Where I stopped in a reading. For a book it's the newest entry with a
    /// stopping point in the book's unit. For a series it's the entry with the
    /// furthest issue, with the position worked out from the saved list (a
    /// tie goes to the newer entry).
    func currentStop(in reading: Reading) -> (value: Int, label: String?)? {
        let stops = reading.entriesByDate.filter { $0.unitValue == unit && $0.progressValue != nil }
        guard isSeries else {
            return stops.last.map { ($0.progressValue!, $0.progressLabel) }
        }
        let list = issues
        var best: (value: Int, label: String?)?
        for entry in stops {
            guard let position = list?.position(for: entry) ?? entry.progressValue else { continue }
            if best == nil || position >= best!.value { best = (position, entry.progressLabel) }
        }
        return best
    }
}

public extension Reading {
    var endedReasonValue: EndedReason? { endedReason.map(EndedReason.init(rawString:)) }

    var entriesByDate: [Entry] { (entries ?? []).sorted { $0.createdAt < $1.createdAt } }

    var reviewEntry: Entry? { (entries ?? []).first { $0.kindValue == .review } }

    /// 1 for the first read, 2 for the first reread, and so on.
    var ordinal: Int {
        let sorted = (book?.readings ?? []).sorted { $0.startedAt < $1.startedAt }
        return (sorted.firstIndex { $0.id == id } ?? 0) + 1
    }
}

public extension Entry {
    var kindValue: EntryKind { EntryKind(rawString: kind) }

    var unitValue: ProgressUnit? { progressUnit.map(ProgressUnit.init(rawString:)) }

    var isBlank: Bool { body.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    var book: Book? { reading?.book }

    var isMark: Bool { kindValue == .mark }
}
