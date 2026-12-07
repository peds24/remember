import RememberKit
import SwiftUI

/// Where I stopped, back and forward, New entry, and Delete entry.
struct EntryFooterView: View {
    let entry: Entry
    let book: Book
    @Environment(Navigator.self) private var navigator
    @State private var confirmDelete = false

    private var siblings: [Entry] { book.navigableEntries }
    private var index: Int? { siblings.firstIndex { $0.id == entry.id } }

    var body: some View {
        HStack(spacing: 12) {
            if entry.kindValue != .review {
                if book.isSeries {
                    IssueField(entry: entry, book: book)
                } else {
                    StoppedAtField(entry: entry, book: book)
                }
            }
            Spacer()
            Button {
                step(-1)
            } label: {
                Image(systemName: "chevron.left")
            }
            .disabled((index ?? 0) == 0)
            .accessibilityLabel("Older entry")
            Button {
                step(1)
            } label: {
                Image(systemName: "chevron.right")
            }
            .disabled(index.map { $0 >= siblings.count - 1 } ?? true)
            .accessibilityLabel("Newer entry")
            if book.isCurrent {
                Button("New entry") { navigator.newEntry(in: book) }
            }
            Button("Delete entry", role: .destructive) { confirmDelete = true }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .overlay(alignment: .bottomLeading) {
            if let error = navigator.lastError?.errorDescription {
                Text(error).font(.footnote).foregroundStyle(Color.rememberSecondaryText)
                    .padding(.leading, 16).offset(y: 14)
            }
        }
        .confirmationDialog("Delete this entry?", isPresented: $confirmDelete) {
            Button("Delete", role: .destructive) {
                let bookID = book.id
                try? navigator.library.delete(entry)
                navigator.select(.book(bookID))
            }
        }
    }

    private func step(_ offset: Int) {
        guard let index, siblings.indices.contains(index + offset) else { return }
        navigator.navigate(to: .entry(siblings[index + offset].id))
    }
}

/// "Stopped at page [ ]". Submitting a number saves it; an empty field
/// changes nothing.
private struct StoppedAtField: View {
    let entry: Entry
    let book: Book
    @Environment(Navigator.self) private var navigator
    @State private var text = ""
    @State private var error: LibraryError?
    @State private var overBy: Int?

    var body: some View {
        HStack(spacing: 6) {
            Text("Stopped at \(book.unit.rawString)")
            TextField("", text: $text)
                .frame(width: 60)
                .textFieldStyle(.roundedBorder)
                .accessibilityIdentifier("stoppedAtField")
                .overlay {
                    if entry.kindValue == .session, entry.progressValue == nil {
                        RoundedRectangle(cornerRadius: 5).stroke(Color.accentColor, lineWidth: 2)
                    }
                }
                .onSubmit { save(raisingTotal: false) }
            if let error {
                Text(error.errorDescription ?? "").font(.footnote).foregroundStyle(Color.rememberSecondaryText)
                if case .progress(.overTotal(_, let unit)) = error, let overBy {
                    Button("Change to \(overBy) \(ProgressValidator.unitName(unit, count: overBy))") {
                        save(raisingTotal: true)
                    }
                }
            }
        }
        .onAppear { text = entry.progressValue.map(String.init) ?? "" }
        .onChange(of: entry.id) { text = entry.progressValue.map(String.init) ?? "" }
    }

    private func save(raisingTotal: Bool) {
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return }
        guard let value = Int(trimmed) else {
            error = .progress(.negative)
            return
        }
        do {
            try navigator.library.setProgress(value, on: entry, raisingTotal: raisingTotal)
            error = nil
            overBy = nil
        } catch let failure as LibraryError {
            error = failure
            overBy = value
        } catch {}
    }
}

/// "Issue [ ]" for a series. The next issue is the placeholder, and Tab or
/// Enter on an empty field takes it.
private struct IssueField: View {
    let entry: Entry
    let book: Book
    @Environment(Navigator.self) private var navigator
    @State private var text = ""
    @State private var error: String?

    private var stop: Int? {
        entry.reading.flatMap { book.currentStop(in: $0)?.value }
    }

    private var suggested: String? { book.issues?.next(after: stop)?.label }

    var body: some View {
        HStack(spacing: 6) {
            Text("Issue")
            TextField(suggested.map { "#\($0)" } ?? "#", text: $text)
                .frame(width: 90)
                .accessibilityIdentifier("issueField")
                .textFieldStyle(.roundedBorder)
                .textInputSuggestions(DisplayText.issueSuggestions(book.issues, around: stop), id: \.self) {
                    Text("#\($0)").textInputCompletion($0)
                }
                .overlay {
                    if entry.kindValue == .session, entry.progressValue == nil {
                        RoundedRectangle(cornerRadius: 5).stroke(Color.accentColor, lineWidth: 2)
                    }
                }
                .onSubmit(accept)
                .onKeyPress(.tab) {
                    guard text.isEmpty, let suggested else { return .ignored }
                    text = suggested
                    accept()
                    return .handled
                }
            if let error { Text(error).font(.footnote).foregroundStyle(Color.rememberSecondaryText) }
        }
        .onAppear { text = entry.progressLabel ?? "" }
        .onChange(of: entry.id) { text = entry.progressLabel ?? "" }
    }

    private func accept() {
        let label = text.trimmingCharacters(in: .whitespaces).isEmpty ? (suggested ?? "") : text
        do {
            try navigator.library.setIssue(label, on: entry)
            text = entry.progressLabel ?? label
            error = nil
            navigator.didSaveIssue(on: book)
        } catch {
            self.error = error.localizedDescription
        }
    }
}
