import RememberKit
import SwiftUI

/// A comic series: its issues, the next one, and series actions.
struct SeriesOverviewView: View {
    let book: Book
    @Environment(Navigator.self) private var navigator
    @Environment(\.services) private var services
    @State private var error: String?
    @State private var editing = false
    @State private var confirmStop = false
    @State private var confirmDelete = false
    @State private var refreshing = false

    private var library: Library { navigator.library }
    private var reading: Reading? { book.shownReading }
    private var stop: Int? { reading.flatMap { book.currentStop(in: $0)?.value } }
    private var next: IssueList.Item? { book.issues?.next(after: stop) }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    header
                    actions
                    IssueGroups(book: book)
                }
                .padding(24)
                .frame(maxWidth: 720, alignment: .leading)
                .frame(maxWidth: .infinity)
            }
            StatsBarView(book: book, reading: reading)
        }
        .background(Color.rememberBackground)
        .task(id: book.id) { await services?.refresher.refreshIfStale(book) }
        .sheet(isPresented: $editing) { EditBookSheet(book: book) }
        .confirmationDialog("Stop reading \(book.title)?", isPresented: $confirmStop) {
            Button("Stop reading") { run { try library.stopReading(book) } }
        }
        .confirmationDialog("Delete \(book.title) and all its entries?", isPresented: $confirmDelete) {
            Button("Delete", role: .destructive) {
                run {
                    try library.deleteBook(book)
                    navigator.select(.none)
                }
            }
        }
    }

    private var header: some View {
        HStack(alignment: .top, spacing: 16) {
            CoverView(data: book.coverImage, comic: true)
            VStack(alignment: .leading, spacing: 4) {
                Text(book.displayTitle).font(.literata(size: 24))
                if let publisher = book.publisher {
                    Text(publisher).foregroundStyle(Color.rememberSecondaryText)
                }
                if book.isCurrent, let next { Text(nextLine(next)).padding(.top, 6) }
            }
        }
    }

    private func nextLine(_ item: IssueList.Item) -> String {
        switch NextIssueCheck.result(list: book.issues, position: stop, today: todayDay) {
        case .askToStart: "Next: #\(item.label) · out now"
        case .comesOut(_, let day): "Next: #\(item.label) · comes out \(IssueList.displayDay(day, today: todayDay))"
        default: "Next: #\(item.label) · no date yet"
        }
    }

    private var actions: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                if book.isCurrent {
                    Button("New entry") { navigator.newEntry(in: book) }
                    Button(next.map { "Mark #\($0.label) read" } ?? "Mark read") {
                        run { try library.addMark(on: book, value: nil, label: nil) }
                    }
                    .disabled(next == nil)
                    if book.source == BookSource.metron.rawString {
                        Button("Refresh issues") {
                            refreshing = true
                            Task {
                                await services?.refresher.refresh(book)
                                refreshing = false
                            }
                        }
                        .disabled(refreshing)
                    }
                    Button("Finish") { run { navigator.select(.entry(try library.finish(book).id)) } }
                    Button("Stop reading") { confirmStop = true }
                } else {
                    Button("Resume") { run { try library.resume(book) } }
                }
                Button("Edit series") { editing = true }
                Button("Delete series", role: .destructive) { confirmDelete = true }
            }
            if let message = error ?? navigator.lastError?.errorDescription {
                Text(message).font(.footnote).foregroundStyle(Color.rememberSecondaryText)
            }
        }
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

/// Entries and marks grouped under issue headers, furthest issue first.
private struct IssueGroups: View {
    let book: Book
    @Environment(Navigator.self) private var navigator

    private struct Group: Identifiable {
        let id: String
        let title: String
        let position: Int
        var entries: [Entry]
    }

    private var groups: [Group] {
        let list = book.issues
        var byKey: [String: Group] = [:]
        for entry in book.allEntriesByDate.reversed() {
            let key: String
            let title: String
            let position: Int
            if entry.unitValue == .issue, let value = entry.progressValue {
                position = list?.position(for: entry) ?? value
                let label = entry.progressLabel ?? String(value)
                key = "issue-\(label.lowercased())"
                title = "#\(label)"
            } else {
                position = entry.kindValue == .review ? Int.max : Int.max - 1
                key = entry.kindValue == .review ? "review" : "none"
                title = entry.kindValue == .review ? "Review" : "No issue yet"
            }
            byKey[key, default: Group(id: key, title: title, position: position, entries: [])].entries.append(entry)
        }
        return byKey.values.sorted { $0.position > $1.position }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            ForEach(groups) { group in
                VStack(alignment: .leading, spacing: 4) {
                    Text(group.title).font(.headline)
                    ForEach(group.entries) { entry in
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
    }
}
