import KeyboardShortcuts
import RememberKit
import SwiftData
import SwiftUI

/// The main window with nothing open: every book I'm reading, with my last
/// line, where I stopped and when, and one button to keep going.
struct PickUpView: View {
    @Query private var books: [Book]
    @Environment(Navigator.self) private var navigator

    var body: some View {
        let cards = PickUp.cards(for: books, today: .now, calendar: .current)
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text(cards.isEmpty ? "Nothing on the go" : "Where you left off")
                    .font(.literata(size: 24))
                    .accessibilityIdentifier("pickUpTitle")
                if cards.isEmpty {
                    nothingOnTheGo
                } else {
                    ForEach(cards) { card in
                        if let book = books.first(where: { $0.id == card.id }) {
                            PickUpCard(card: card, book: book)
                        }
                    }
                }
            }
            .padding(28)
            .frame(maxWidth: 680, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .background(Color.rememberBackground)
    }

    private var nothingOnTheGo: some View {
        VStack(alignment: .leading, spacing: 10) {
            Button("＋ Add a book") { navigator.openAdd() }
                .controlSize(.large)
            let shortcut = KeyboardShortcuts.getShortcut(for: .toggleCommandBar)?.description ?? "the shortcut"
            Text("Or press \(shortcut) and type add")
                .font(.footnote)
                .foregroundStyle(Color.rememberSecondaryText)
        }
    }
}

private struct PickUpCard: View {
    let card: PickUp.Card
    let book: Book
    @Environment(Navigator.self) private var navigator

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            // Anywhere but the button opens the book.
            Button { navigator.navigate(to: .book(card.id)) } label: {
                HStack(alignment: .top, spacing: 14) {
                    CoverView(data: book.coverImage, comic: card.isComic, width: 48)
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 8) {
                            Text(book.displayTitle).font(.headline)
                            if let pill = card.pill {
                                Text(pill)
                                    .font(.caption)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 2)
                                    .background(Color.accentColor.opacity(0.14), in: Capsule())
                                    .foregroundStyle(Color.accentColor)
                            }
                        }
                        Text(card.lastLine.map { "“\($0)”" } ?? "No entries yet")
                            .font(.literata(size: 15))
                            .foregroundStyle(card.lastLine == nil ? Color.rememberSecondaryText : Color.rememberText)
                            .lineLimit(2)
                        if let whereAndWhen = card.whereAndWhen {
                            Text(whereAndWhen).font(.caption).foregroundStyle(Color.rememberSecondaryText)
                        }
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel([book.displayTitle, card.pill, card.lastLine ?? "No entries yet", card.whereAndWhen]
                .compactMap { $0 }.joined(separator: ", "))

            Button(actionTitle) { navigator.newEntry(in: book) }
                .accessibilityIdentifier("pickUpAction")
        }
        .padding(14)
        .background(Color.rememberBackground, in: RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.rememberTab, lineWidth: 1))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("pickUpCard")
    }

    private var actionTitle: String {
        switch card.action {
        case .readNext(let label): "Read #\(label)"
        case .continueReading: "Continue"
        case .start: "Start"
        }
    }
}
