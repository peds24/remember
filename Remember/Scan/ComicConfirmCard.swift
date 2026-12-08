import RememberKit
import SwiftUI

/// What the scanner read on a comic, and the issue Metron found for it. I
/// confirm before anything is added. Editing a digit and pressing Return
/// looks it up again.
struct ComicConfirmCard: View {
    @Bindable var model: ComicConfirmModel
    let add: (IssueCandidate) -> Void
    let scanAgain: () -> Void
    let cancel: () -> Void
    @FocusState private var addOnFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            result.frame(minHeight: 90, alignment: .topLeading)
            HStack(spacing: 8) {
                Text("Read:").foregroundStyle(Color.rememberSecondaryText)
                TextField("UPC", text: $model.upc)
                    .font(.body.monospacedDigit())
                    .frame(width: 130)
                    .accessibilityIdentifier("upcField")
                    .onSubmit(lookUp)
                TextField("Add-on", text: $model.addOn)
                    .font(.body.monospacedDigit())
                    .frame(width: 70)
                    .focused($addOnFocused)
                    .accessibilityIdentifier("addOnField")
                    .onSubmit(lookUp)
            }
            .textFieldStyle(.roundedBorder)
            HStack {
                Button("Scan again", action: scanAgain)
                Spacer()
                Button("Cancel", role: .cancel, action: cancel).keyboardShortcut(.cancelAction)
                if case .one(let issue) = model.state {
                    Button("Add #\(issue.label)") { add(issue) }.keyboardShortcut(.defaultAction)
                }
            }
        }
        // The first lookup is started by the scanner when it makes the card.
        .onAppear {
            if model.addOn.isEmpty { addOnFocused = true }
        }
    }

    @ViewBuilder private var result: some View {
        switch model.state {
        case .needsAddOn:
            Text(ComicConfirmModel.addOnHint)
                .foregroundStyle(Color.rememberSecondaryText)
        case .lookingUp:
            HStack {
                ProgressView().controlSize(.small)
                Text("Looking up…")
            }
        case .one(let issue):
            IssueSummary(issue: issue)
        case .several(let issues):
            VStack(alignment: .leading, spacing: 6) {
                ForEach(issues, id: \.metronID) { issue in
                    Button { add(issue) } label: { IssueSummary(issue: issue) }
                        .buttonStyle(.plain)
                }
            }
        case .problem(let message):
            Text(message).foregroundStyle(Color.rememberSecondaryText)
        }
    }

    private func lookUp() {
        Task { await model.lookUp() }
    }
}

/// Cover, "Absolute Batman #1", and "Absolute Batman (2024) · Scott Snyder".
private struct IssueSummary: View {
    let issue: IssueCandidate

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            AsyncImage(url: issue.coverURL) { image in
                image.resizable().scaledToFill()
            } placeholder: {
                Color.rememberTab
            }
            .frame(width: 56, height: 84)
            .clipShape(RoundedRectangle(cornerRadius: 4))
            VStack(alignment: .leading, spacing: 4) {
                Text("\(issue.series.name) #\(issue.label)").font(.headline)
                Text([issue.series.startYear.map { "\(issue.series.name) (\($0))" } ?? issue.series.name,
                      issue.writers.isEmpty ? nil : issue.writers]
                    .compactMap { $0 }.joined(separator: " · "))
                    .foregroundStyle(Color.rememberSecondaryText)
            }
        }
        .accessibilityElement(children: .combine)
    }
}
