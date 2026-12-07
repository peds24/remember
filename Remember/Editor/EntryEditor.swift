import RememberKit
import SwiftUI

/// A plain text box until the editor gets built from its own design. It's
/// told the entry's kind and picks its own prompt.
struct EntryEditor: View {
    @Binding var text: String
    let kind: EntryKind

    private var prompt: String {
        kind == .review ? "How was it overall?" : "What happened? Who showed up?"
    }

    var body: some View {
        TextEditor(text: $text)
            .font(.literata(size: 15))
            .lineSpacing(5)
            .scrollContentBackground(.hidden)
            .foregroundStyle(Color.rememberText)
            .overlay(alignment: .topLeading) {
                if text.isEmpty {
                    Text(prompt)
                        .font(.literata(size: 15))
                        .foregroundStyle(Color.rememberSecondaryText)
                        .padding(.leading, 5)
                        .allowsHitTesting(false)
                }
            }
            .frame(maxWidth: 680)
            .frame(maxWidth: .infinity)
    }
}
