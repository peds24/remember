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
}
