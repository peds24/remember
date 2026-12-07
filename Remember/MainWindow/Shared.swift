import AppKit
import RememberKit
import SwiftUI

/// A saved cover, or a placeholder with the book's icon.
struct CoverView: View {
    let data: Data?
    let comic: Bool
    var width: CGFloat = 80

    var body: some View {
        Group {
            if let data, let image = NSImage(data: data) {
                Image(nsImage: image).resizable().aspectRatio(contentMode: .fit)
            } else {
                RoundedRectangle(cornerRadius: 4)
                    .fill(Color.rememberTab)
                    .overlay(Image(systemName: comic ? "book.pages" : "book.closed")
                        .foregroundStyle(Color.rememberSecondaryText))
                    .aspectRatio(2 / 3, contentMode: .fit)
            }
        }
        .frame(width: width)
    }
}

/// A cover from a lookup result's URL.
struct RemoteCoverView: View {
    let url: URL?

    var body: some View {
        AsyncImage(url: url) { image in
            image.resizable().aspectRatio(contentMode: .fit)
        } placeholder: {
            RoundedRectangle(cornerRadius: 3).fill(Color.rememberTab)
        }
        .frame(width: 36, height: 54)
    }
}

extension Book {
    /// Series and collected editions get the comic icon.
    var isComic: Bool { isSeries || formatValue == .collected }

    /// "Absolute Batman (2024)" for a series with a start year.
    var displayTitle: String {
        if isSeries, let startYear { return "\(title) (\(startYear))" }
        return title
    }

    /// The open reading, else the newest one.
    var shownReading: Reading? { openReading ?? latestReading }
}

/// Stars, read-only.
struct StarsText: View {
    let rating: Int?

    var body: some View {
        if let rating {
            Text(String(repeating: "★", count: rating) + String(repeating: "☆", count: 5 - rating))
                .foregroundStyle(Color.accentColor)
        }
    }
}

/// Five stars. Clicking the current rating clears it.
struct ReviewRatingView: View {
    let reading: Reading
    @Environment(Navigator.self) private var navigator
    @State private var error: String?

    var body: some View {
        HStack(spacing: 4) {
            ForEach(1...5, id: \.self) { star in
                Button {
                    rate(star)
                } label: {
                    Image(systemName: star <= (reading.rating ?? 0) ? "star.fill" : "star")
                        .foregroundStyle(Color.accentColor)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(star) stars")
            }
            if let error { Text(error).foregroundStyle(.red).font(.footnote) }
        }
    }

    private func rate(_ star: Int) {
        do {
            try navigator.library.setRating(reading.rating == star ? nil : star, on: reading)
            error = nil
        } catch {
            self.error = error.localizedDescription
        }
    }
}

extension Date {
    var shortDay: String { formatted(date: .abbreviated, time: .omitted) }
}

/// Today in my time zone, as the issue list's day strings.
var todayDay: String { IssueList.day(.now, calendar: .current) }
