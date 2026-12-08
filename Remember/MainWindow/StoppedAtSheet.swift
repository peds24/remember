import RememberKit
import SwiftUI

/// "Where did you stop?" (or "Which issue?" for a series) before leaving
/// an entry with text and no stopping point.
struct StoppedAtSheet: View {
    let pending: PendingExit
    @Environment(Navigator.self) private var navigator
    @State private var text = ""
    @State private var error: LibraryError?
    @State private var overBy: Int?

    private var suggestion: String? {
        if case .askForIssue(let suggested) = pending.decision { return suggested }
        return nil
    }

    private var asksForIssue: Bool {
        if case .askForIssue = pending.decision { return true }
        return false
    }

    private var canSave: Bool {
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        if asksForIssue { return !trimmed.isEmpty }
        return Int(trimmed).map { $0 >= 0 } ?? false
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(asksForIssue ? "Which issue?" : "Where did you stop?").font(.headline)
            TextField(asksForIssue ? "#" : "Page", text: $text)
                .accessibilityIdentifier("sheetField")
                .textFieldStyle(.roundedBorder)
                .frame(width: 160)
            if let error {
                Text(error.errorDescription ?? "").font(.footnote).foregroundStyle(Color.rememberSecondaryText)
                if case .progress(.overTotal(_, let unit)) = error, let overBy {
                    Button("Change to \(overBy) \(ProgressValidator.unitName(unit, count: overBy))") {
                        resolve(.saved(overBy, raisingTotal: true))
                    }
                }
            }
            HStack {
                Button("Delete entry", role: .destructive) { resolve(.deleted) }
                Spacer()
                Button("Cancel") { resolve(.cancelled) }.keyboardShortcut(.cancelAction)
                Button("Save", action: save).keyboardShortcut(.defaultAction).disabled(!canSave)
            }
        }
        .padding(20)
        .frame(width: 360)
        .onAppear { text = suggestion ?? "" }
    }

    private func save() {
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        if asksForIssue {
            resolve(.savedIssue(trimmed))
        } else if let value = Int(trimmed) {
            overBy = value
            resolve(.saved(value, raisingTotal: false))
        }
    }

    private func resolve(_ outcome: PendingOutcome) {
        error = navigator.resolvePendingExit(outcome)
    }
}
