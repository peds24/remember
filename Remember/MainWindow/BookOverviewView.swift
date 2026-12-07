import RememberKit
import SwiftData
import SwiftUI

/// A book with no entry selected: header, entries, and actions. A series
/// shows `SeriesOverviewView`.
struct BookOverviewView: View {
    @Query private var books: [Book]

    init(id: UUID) {
        _books = Query(filter: #Predicate<Book> { $0.id == id })
    }

    var body: some View {
        if let book = books.first {
            if book.isSeries {
                SeriesOverviewView(book: book)
            } else {
                PlainBookOverview(book: book)
            }
        }
    }
}

private struct PlainBookOverview: View {
    let book: Book
    @Environment(Navigator.self) private var navigator

    private var readings: [Reading] {
        (book.readings ?? []).sorted { $0.startedAt > $1.startedAt }
    }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    HStack(alignment: .top, spacing: 16) {
                        CoverView(data: book.coverImage, comic: book.isComic)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(book.title).font(.literata(size: 24))
                            if !book.author.isEmpty {
                                Text(book.author).foregroundStyle(Color.rememberSecondaryText)
                            }
                        }
                    }
                    BookActions(book: book)
                    ForEach(readings) { reading in
                        ReadingSection(book: book, reading: reading, showHeader: readings.count > 1)
                    }
                }
                .padding(24)
                .frame(maxWidth: 720, alignment: .leading)
                .frame(maxWidth: .infinity)
            }
            StatsBarView(book: book, reading: book.shownReading)
        }
        .background(Color.rememberBackground)
    }
}

/// One reading's entries, newest first, with its dates and rating once
/// it has ended.
private struct ReadingSection: View {
    let book: Book
    let reading: Reading
    let showHeader: Bool
    @Environment(Navigator.self) private var navigator

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if showHeader || reading.endedAt != nil {
                HStack {
                    if showHeader { Text(DisplayText.readLabel(reading.ordinal)).font(.headline) }
                    if let ended = reading.endedAt {
                        Text("\(reading.startedAt.shortDay) – \(ended.shortDay)")
                        Text(reading.endedReasonValue == .stopped ? "Stopped" : "Finished")
                        StarsText(rating: reading.rating)
                    }
                }
                .foregroundStyle(Color.rememberSecondaryText)
            }
            ForEach(reading.entriesByDate.reversed()) { entry in
                if entry.isMark {
                    MarkRow(mark: entry)
                } else {
                    Button {
                        navigator.navigate(to: .entry(entry.id))
                    } label: {
                        EntrySummaryRow(entry: entry)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

/// Date, kind, where I stopped, and the first line.
struct EntrySummaryRow: View {
    let entry: Entry

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 6) {
                Text(entry.createdAt.shortDay)
                Text(entry.kindValue == .review ? "Review" : "Entry")
                if let stop = DisplayText.stoppedAt(entry) { Text("Stopped at \(stop)") }
            }
            .font(.caption)
            .foregroundStyle(Color.rememberSecondaryText)
            let line = DisplayText.firstLine(of: entry)
            if !line.isEmpty { Text(line).lineLimit(1) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 6)
        .contentShape(Rectangle())
    }
}

private struct BookActions: View {
    let book: Book
    @Environment(Navigator.self) private var navigator
    @State private var error: String?
    @State private var editing = false
    @State private var confirmStop = false
    @State private var confirmDelete = false

    private var library: Library { navigator.library }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                if book.isCurrent {
                    Button("New entry") { navigator.newEntry(in: book) }
                    Button("Finish") { run { navigator.select(.entry(try library.finish(book).id)) } }
                    Button("Stop reading") { confirmStop = true }
                } else {
                    Button("Read again") {
                        run {
                            try library.readAgain(book)
                            navigator.select(.entry(try library.startEntry(for: book).id))
                        }
                    }
                    Button(book.latestReading?.endedReasonValue == .stopped ? "Undo stop" : "Undo finish") {
                        run { try library.undoFinish(book) }
                    }
                }
                Button("Edit book") { editing = true }
                Button("Delete book", role: .destructive) { confirmDelete = true }
            }
            if let message = error ?? navigator.lastError?.errorDescription {
                Text(message).font(.footnote).foregroundStyle(Color.rememberSecondaryText)
            }
        }
        .sheet(isPresented: $editing) { EditBookSheet(book: book) }
        .confirmationDialog("Stop reading \(book.title)?", isPresented: $confirmStop) {
            Button("Stop reading") { run { try library.stopReading(book) } }
        }
        .confirmationDialog(deleteQuestion, isPresented: $confirmDelete) {
            Button("Delete", role: .destructive) {
                run {
                    try library.deleteBook(book)
                    navigator.select(.none)
                }
            }
        }
    }

    private var deleteQuestion: String {
        let count = book.allEntriesByDate.count
        return "Delete \(book.title) and its \(count) \(count == 1 ? "entry" : "entries")?"
    }

    private func run(_ action: () throws -> Void) {
        do {
            try action()
            error = nil
        } catch {
            self.error = error.localizedDescription
        }
    }
}
