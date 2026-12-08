import RememberKit
import SwiftUI

/// The strip at the bottom of the entry view and the overview.
struct StatsBarView: View {
    let book: Book
    let reading: Reading?
    @AppStorage(ReadingPace.defaultsKey) private var pace = ReadingPace.defaultMinutesPerPage

    var body: some View {
        if let reading {
            Text(BookStats.make(book: book, reading: reading, minutesPerPage: pace,
                                today: .now, calendar: .current).displayString)
                .font(.callout)
                .foregroundStyle(Color.rememberSecondaryText)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .accessibilityIdentifier("statsBar")
        }
    }
}
