import RememberKit
import SwiftData
import SwiftUI

/// Current reads, then a collapsed "Finished" section. Each book opens to
/// its entries, newest first.
struct SidebarView: View {
    @Query private var books: [Book]
    @State private var finishedOpen = false
    @Environment(Navigator.self) private var navigator

    var body: some View {
        List {
            // Back to the page with nothing open. ⌘0 does the same.
            Button { navigator.navigate(to: .none) } label: {
                Label("Where you left off", systemImage: "house")
                    .fontWeight(navigator.selection == .none ? .semibold : .regular)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("sidebarPickUp")
            Section("Reading") {
                ForEach(LibraryOrdering.currentReads(books)) { BookRow(book: $0) }
            }
            Section("Finished", isExpanded: $finishedOpen) {
                ForEach(LibraryOrdering.finished(books)) { BookRow(book: $0) }
            }
        }
        .listStyle(.sidebar)
        .scrollContentBackground(.hidden)
        .background(Color.rememberSidebar)
        // Like Reminders' "Add List": always at the bottom of the sidebar.
        .safeAreaInset(edge: .bottom) {
            HStack(spacing: 12) {
                Button { navigator.openAdd() } label: { Label("Add", systemImage: "plus") }
                    .accessibilityIdentifier("sidebarAdd")
                Button { navigator.openScanner() } label: { Image(systemName: "camera") }
                    .accessibilityLabel("Scan a barcode")
                    .help("Scan a barcode")
                Spacer()
            }
            .buttonStyle(.borderless)
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
        }
    }
}

private struct BookRow: View {
    let book: Book
    @Environment(Navigator.self) private var navigator
    @State private var open = false

    var body: some View {
        DisclosureGroup(isExpanded: $open) {
            ForEach(book.allEntriesByDate.reversed()) { entry in
                if entry.isMark {
                    MarkRow(mark: entry)
                } else {
                    EntryRow(entry: entry)
                }
            }
        } label: {
            Button {
                navigator.navigate(to: .book(book.id))
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: book.isComic ? "book.pages" : "book.closed")
                    Text(book.displayTitle).lineLimit(1)
                    if book.latestReading?.endedReasonValue == .stopped {
                        Text("Stopped").font(.caption).foregroundStyle(Color.rememberSecondaryText)
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .fontWeight(navigator.selection == .book(book.id) ? .semibold : .regular)
        }
    }
}

private struct EntryRow: View {
    let entry: Entry
    @Environment(Navigator.self) private var navigator

    var body: some View {
        Button {
            navigator.navigate(to: .entry(entry.id))
        } label: {
            VStack(alignment: .leading, spacing: 1) {
                Text(entry.createdAt.shortDay).font(.caption).foregroundStyle(Color.rememberSecondaryText)
                let line = DisplayText.firstLine(of: entry)
                Text(line.isEmpty ? (entry.kindValue == .review ? "Review" : "Empty entry") : line)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .fontWeight(navigator.selection == .entry(entry.id) ? .semibold : .regular)
    }
}

/// A thin row for a mark, with "Delete mark".
struct MarkRow: View {
    let mark: Entry
    @Environment(Navigator.self) private var navigator

    var body: some View {
        Text(DisplayText.markLine(mark, today: todayDay, calendar: .current))
            .font(.caption)
            .foregroundStyle(Color.rememberSecondaryText)
            .lineLimit(1)
            .contextMenu {
                Button("Delete mark", role: .destructive) { try? navigator.library.delete(mark) }
            }
    }
}
