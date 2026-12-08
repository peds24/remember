import RememberKit
import SwiftData
import SwiftUI

/// One entry: header, the next-issue banner, the editor, the footer, and
/// the stats for the entry's reading.
struct EntryDetailView: View {
    @Query private var entries: [Entry]

    init(id: UUID) {
        _entries = Query(filter: #Predicate<Entry> { $0.id == id })
    }

    var body: some View {
        if let entry = entries.first, let book = entry.book {
            EntryContent(entry: entry, book: book)
        }
    }
}

private struct EntryContent: View {
    @Bindable var entry: Entry
    let book: Book
    @Environment(Navigator.self) private var navigator

    var body: some View {
        VStack(spacing: 0) {
            header
            if let notice = navigator.notice { NoticeBanner(notice: notice) }
            EntryEditor(text: $entry.body, kind: entry.kindValue)
                .accessibilityIdentifier("entryEditor")
                .padding(.horizontal, 24)
            if entry.kindValue == .review, let reading = entry.reading {
                ReviewRatingView(reading: reading).padding(.bottom, 8)
            }
            Divider()
            EntryFooterView(entry: entry, book: book)
            StatsBarView(book: book, reading: entry.reading)
        }
        .background(Color.rememberBackground)
    }

    private var header: some View {
        HStack(spacing: 8) {
            Text(entry.createdAt.formatted(date: .long, time: .shortened))
            Text(entry.kindValue == .review ? "Review" : "Entry")
            if let ordinal = entry.reading?.ordinal, ordinal > 1 {
                Text(DisplayText.readLabel(ordinal))
            }
            Spacer()
        }
        .font(.callout)
        .foregroundStyle(Color.rememberSecondaryText)
        .padding(.horizontal, 24)
        .padding(.vertical, 10)
    }
}

/// "#16 is out. Start it?" and friends. The editor keeps focus.
private struct NoticeBanner: View {
    let notice: NextIssueResult
    @Environment(Navigator.self) private var navigator

    var body: some View {
        HStack {
            switch notice {
            case .askToStart(let item):
                Text("#\(item.label) is out. Start it?")
                Spacer()
                Button("Start") { navigator.startNextIssue() }
                Button("Not now") { navigator.dismissNotice() }
            case .comesOut(let item, let day):
                Text("#\(item.label) comes out \(IssueList.displayDay(day, today: todayDay))")
                Spacer()
                closeButton
            case .noDate(let item):
                Text("#\(item.label) has no date yet")
                Spacer()
                closeButton
            case .nothing:
                EmptyView()
            }
        }
        .focusable(false)
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(Color.accentColor.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))
        .padding(.horizontal, 24)
        .padding(.bottom, 8)
    }

    private var closeButton: some View {
        Button {
            navigator.dismissNotice()
        } label: {
            Image(systemName: "xmark")
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Close")
    }
}
