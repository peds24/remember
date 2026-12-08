#if DEBUG
import RememberKit
import SwiftUI

/// Debug builds only, for the manual checks. Step 6 removes it.
struct DebugCommands: Commands {
    let services: AppServices?
    @Environment(\.openWindow) private var openWindow

    var body: some Commands {
        CommandMenu("Debug") {
            if let services {
                let navigator = services.navigator
                Button("Show Command Bar") { services.panelController.show() }
                Button("Open Main Window") { services.showMainWindow() }
                Button("Add Book…") { navigator.navigate(to: .add(query: "project hail mary")) }
                Button("Add by code…") { openWindow(id: "debug-add-code") }
                Button("Add Sample Book") {
                    if let book = try? services.library.addBook(
                        .manual(title: "Test Book", author: "", pageCount: 320),
                        unit: .page, chapterCount: nil, cover: nil) {
                        navigator.navigate(to: .book(book.id))
                    }
                }
                Button("Show Where You Left Off") { navigator.navigate(to: .none) }
                Button("Write in Selected Book") {
                    if let book = navigator.selectedBook { navigator.newEntry(in: book) }
                }
                Divider()
                let noSeries = navigator.selectedBook?.isSeries != true
                Button("Load stub issue list (next out)") { loadStub(services, nextInDays: -1) }
                    .disabled(noSeries)
                Button("Load stub issue list (next later)") { loadStub(services, nextInDays: 30) }
                    .disabled(noSeries)
            }
        }
    }

    /// The issue I'll log next (the one after where I stopped) is already
    /// out, and the one after that comes out `nextInDays` from today, so
    /// logging an issue shows the banner the check expects (M3, M4).
    /// Earlier issues get past dates so the order holds. IDs and labels are
    /// kept.
    @MainActor
    private func loadStub(_ services: AppServices, nextInDays: Int) {
        guard let book = services.navigator.selectedBook, book.isSeries,
              let reading = book.shownReading else { return }
        let stop = book.currentStop(in: reading)?.value ?? 0
        var items = book.issues?.items ?? []
        while items.count < stop + 3 {
            let number = items.count + 1
            items.append(.init(metronID: 990_000 + number, label: "\(number)", coverURL: nil,
                               coverDay: nil, storeDay: nil))
        }
        let calendar = Calendar.current
        func day(_ offset: Int) -> String {
            IssueList.day(calendar.date(byAdding: .day, value: offset, to: .now) ?? .now, calendar: calendar)
        }
        for index in items.indices {
            items[index].coverDay = nil
            if index <= stop {
                items[index].storeDay = day(-30 * (stop - index) - 1)
            } else if index == stop + 1 {
                items[index].storeDay = day(nextInDays)
            } else {
                items[index].storeDay = day(60 + 30 * (index - stop - 2))
            }
        }
        try? services.library.replaceIssueList(IssueList(items: items), on: book)
    }
}

/// "Add by code…": a field that opens the add screen with that query.
struct DebugAddByCodeView: View {
    let services: AppServices?
    @State private var code = ""
    @Environment(\.dismissWindow) private var dismissWindow

    var body: some View {
        Form {
            TextField("UPC or ISBN", text: $code)
            Button("Add") {
                services?.navigator.navigate(to: .add(query: code))
                services?.showMainWindow()
                dismissWindow(id: "debug-add-code")
            }
            .keyboardShortcut(.defaultAction)
            .disabled(code.trimmingCharacters(in: .whitespaces).isEmpty)
        }
        .padding()
        .frame(width: 320)
    }
}
#endif
