import RememberKit
import SwiftUI

/// Edit a book's title, author, counts, and unit, or a series' title and
/// publisher.
struct EditBookSheet: View {
    let book: Book
    @Environment(Navigator.self) private var navigator
    @Environment(\.dismiss) private var dismiss
    @State private var title = ""
    @State private var author = ""
    @State private var pages = ""
    @State private var chapters = ""
    @State private var publisher = ""
    @State private var unit: ProgressUnit = .page
    @State private var error: String?

    var body: some View {
        Form {
            TextField("Title", text: $title).accessibilityIdentifier("titleField")
            if book.isSeries {
                TextField("Publisher", text: $publisher)
            } else {
                TextField("Author", text: $author)
                TextField("Pages", text: $pages).accessibilityIdentifier("pagesField")
                TextField("Chapters", text: $chapters)
                Picker("Track by", selection: $unit) {
                    Text("Pages").tag(ProgressUnit.page)
                    Text("Chapters").tag(ProgressUnit.chapter)
                }
                .pickerStyle(.segmented)
                .disabled(book.hasProgress)
                if book.hasProgress, let message = LibraryError.unitLocked.errorDescription {
                    Text(message).font(.footnote).foregroundStyle(Color.rememberSecondaryText)
                }
            }
            if let error { Text(error).foregroundStyle(.red) }
            HStack {
                Spacer()
                Button("Cancel", role: .cancel) { dismiss() }.keyboardShortcut(.cancelAction)
                Button("Save", action: save).keyboardShortcut(.defaultAction)
            }
        }
        .padding()
        .frame(width: 380)
        .onAppear {
            title = book.title
            author = book.author
            pages = book.pageCount.map(String.init) ?? ""
            chapters = book.chapterCount.map(String.init) ?? ""
            publisher = book.publisher ?? ""
            unit = book.unit
        }
    }

    private func save() {
        do {
            if book.isSeries {
                let trimmed = publisher.trimmingCharacters(in: .whitespaces)
                try navigator.library.updateSeries(book, title: title, publisher: trimmed.isEmpty ? nil : trimmed)
            } else {
                guard let pageCount = number(pages), let chapterCount = number(chapters) else {
                    error = "Counts have to be whole numbers."
                    return
                }
                try navigator.library.updateBook(book, title: title, author: author, pageCount: pageCount,
                                                 chapterCount: chapterCount, unit: unit)
            }
            dismiss()
        } catch {
            self.error = error.localizedDescription
        }
    }

    /// nil for a bad number, .some(nil) for an empty field.
    private func number(_ text: String) -> Int?? {
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        if trimmed.isEmpty { return .some(nil) }
        return Int(trimmed).map { .some($0) }
    }
}
