import Foundation

/// Series search that forgives typos. Metron's own search already matches
/// each word anywhere in a name ("abs batman" finds "Absolute Batman"), but a
/// typo finds nothing. So a search sends up to 3 looser queries, and what
/// comes back is ranked here by how close it is to what I typed.
public enum SeriesSearch {
    public static let maxRequests = 3
    /// Stop sending queries once this many distinct series are found.
    public static let enough = 10

    /// What I typed, then the words but the last, then the words but the
    /// first (a leading "the" left out). A single word gets its first 4
    /// letters instead.
    public static func queries(for text: String) -> [String] {
        let typed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !typed.isEmpty else { return [] }
        let words = words(in: typed)
        var queries = [typed]
        if words.count >= 2 {
            queries.append(words.dropLast().joined(separator: " "))
            queries.append(words.dropFirst().joined(separator: " "))
        } else if let word = words.first, word.count > 4 {
            queries.append(String(word.prefix(4)))
        }
        var seen = Set<String>()
        return Array(queries.filter { !$0.isEmpty && seen.insert($0).inserted }.prefix(maxRequests))
    }

    /// Each series once, the ones matching none of my words dropped, closest
    /// first, at most `enough`.
    public static func rank(_ series: [SeriesCandidate], for text: String) -> [SeriesCandidate] {
        let typedWords = words(in: text)
        guard !typedWords.isEmpty else { return [] }
        let typed = typedWords.joined(separator: " ")
        var seen = Set<Int>()
        let scored = series.enumerated().compactMap { index, candidate -> (Double, Int, SeriesCandidate)? in
            guard seen.insert(candidate.metronID).inserted else { return nil }
            let nameWords = words(in: candidate.name)
            // "spiderman" for "Spider-Man": the words run together count too.
            let together = matches(typedWords.joined(), nameWords.joined())
            let matched = together
                ? typedWords.count
                : typedWords.filter { word in nameWords.contains { matches(word, $0) } }.count
            guard matched > 0 else { return nil }
            let name = nameWords.joined(separator: " ")
            let distance = Double(editDistance(typed, name)) / Double(max(typed.count, name.count, 1))
            let score = Double(matched) / Double(typedWords.count) * 2 + (1 - distance)
            return (score, index, candidate)
        }
        return scored
            .sorted { $0.0 != $1.0 ? $0.0 > $1.0 : $0.1 < $1.1 }
            .prefix(enough)
            .map(\.2)
    }

    // MARK: Words

    /// Lowercased, accents and punctuation gone, a "(2024)" year and a
    /// leading "the" dropped.
    static func words(in text: String) -> [String] {
        var cleaned = text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil).lowercased()
        cleaned = cleaned.replacingOccurrences(of: #"\(\d{4}\)"#, with: " ", options: .regularExpression)
        let words = cleaned
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }
        return words.first == "the" ? Array(words.dropFirst()) : words
    }

    /// Equal, a prefix of 3+ letters, or a typo away (2 for long words).
    static func matches(_ typed: String, _ word: String) -> Bool {
        if typed == word { return true }
        if typed.count >= 3, word.hasPrefix(typed) { return true }
        let allowed = typed.count >= 7 ? 2 : 1
        guard typed.count > allowed, abs(typed.count - word.count) <= allowed else { return false }
        return editDistance(typed, word) <= allowed
    }

    /// Damerau-Levenshtein (with adjacent swaps).
    static func editDistance(_ a: String, _ b: String) -> Int {
        let a = Array(a), b = Array(b)
        if a.isEmpty { return b.count }
        if b.isEmpty { return a.count }
        var d = Array(repeating: Array(repeating: 0, count: b.count + 1), count: a.count + 1)
        for i in 0...a.count { d[i][0] = i }
        for j in 0...b.count { d[0][j] = j }
        for i in 1...a.count {
            for j in 1...b.count {
                let cost = a[i - 1] == b[j - 1] ? 0 : 1
                d[i][j] = min(d[i - 1][j] + 1, d[i][j - 1] + 1, d[i - 1][j - 1] + cost)
                if i > 1, j > 1, a[i - 1] == b[j - 2], a[i - 2] == b[j - 1] {
                    d[i][j] = min(d[i][j], d[i - 2][j - 2] + 1)
                }
            }
        }
        return d[a.count][b.count]
    }
}
