import RememberKit
import SwiftData
import SwiftUI

/// One tab per current read, along the top of the detail area.
struct BinderTabsView: View {
    @Query private var books: [Book]
    @Environment(Navigator.self) private var navigator

    var body: some View {
        let current = LibraryOrdering.currentReads(books)
        if !current.isEmpty {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 2) {
                    ForEach(current) { book in
                        let selected = navigator.selectedBook?.id == book.id
                        Button {
                            navigator.navigate(to: .book(book.id))
                        } label: {
                            HStack(spacing: 5) {
                                if book.isComic { Image(systemName: "book.pages") }
                                Text(book.displayTitle).lineLimit(1)
                            }
                            .padding(.horizontal, 14)
                            .padding(.vertical, 6)
                            .background(selected ? Color.rememberTabSelected : Color.rememberTab,
                                        in: UnevenRoundedRectangle(topLeadingRadius: 6, topTrailingRadius: 6))
                            .foregroundStyle(selected ? Color.rememberText : Color.rememberSecondaryText)
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("binderTab")
                        .accessibilityAddTraits(selected ? .isSelected : [])
                    }
                }
                .padding(.horizontal, 8)
                .padding(.top, 6)
            }
            .background(Color.rememberTab.opacity(0.4))
        }
    }
}
