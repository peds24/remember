import RememberKit
import SwiftUI

/// The field and up to five rows under it.
struct CommandBarView: View {
    @Bindable var model: CommandBarModel
    let controller: CommandPanelController
    @Environment(\.services) private var services
    @FocusState private var focused: Bool

    private var command: ParsedCommand { CommandParser.parse(model.text) }

    private var rows: [CommandRow] {
        let books = (try? services?.library.allBooks()) ?? []
        return CommandSuggestions.rows(for: command, in: books)
    }

    var body: some View {
        VStack(spacing: 0) {
            card
            Spacer(minLength: 0)
        }
        .padding(20)
        .frame(width: CommandPanel.size.width, height: CommandPanel.size.height, alignment: .top)
        .onAppear { focused = true }
        .onChange(of: model.shown) { focused = true }
        .onChange(of: model.text) {
            model.highlight = 0
            model.hint = nil
        }
        .task(id: model.message) {
            guard model.message != nil else { return }
            try? await Task.sleep(for: .seconds(3))
            if !Task.isCancelled { controller.hide() }
        }
    }

    private var card: some View {
        VStack(alignment: .leading, spacing: 0) {
            TextField("add, write, remember, finish, or mark", text: $model.text)
                .textFieldStyle(.plain)
                .font(.literata(size: 22))
                .focused($focused)
                .padding(.horizontal, 18)
                .padding(.vertical, 14)
                .onSubmit(submit)
                .onKeyPress(phases: .down) { _ in
                    // After a mark, any key closes the bar.
                    guard model.message != nil else { return .ignored }
                    controller.hide()
                    return .handled
                }
                .onKeyPress(.upArrow) { move(-1) }
                .onKeyPress(.downArrow) { move(1) }
                .onKeyPress(.escape) {
                    controller.hide()
                    return .handled
                }

            if let hint = model.hint {
                Text(hint)
                    .font(.callout)
                    .foregroundStyle(Color.rememberSecondaryText)
                    .padding(.horizontal, 18)
                    .padding(.bottom, 10)
            }

            if let message = model.message {
                Divider()
                Text(message)
                    .font(.literata(size: 15))
                    .padding(.horizontal, 18)
                    .padding(.vertical, 12)
            } else if !rows.isEmpty {
                Divider()
                VStack(spacing: 0) {
                    ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                        RowView(row: row, highlighted: index == model.highlight)
                            .contentShape(Rectangle())
                            .onTapGesture {
                                model.highlight = index
                                submit()
                            }
                    }
                }
                .padding(6)
            }
        }
        .frame(width: 600, alignment: .leading)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(.separator))
        .shadow(color: .black.opacity(0.25), radius: 16, y: 6)
    }

    private func move(_ offset: Int) -> KeyPress.Result {
        guard model.message == nil, !rows.isEmpty else { return .ignored }
        model.highlight = min(max(model.highlight + offset, 0), rows.count - 1)
        return .handled
    }

    private func submit() {
        guard model.message == nil, let runner = services?.commandRunner else { return }
        let command = command
        let rows = rows
        let row = rows.indices.contains(model.highlight) ? rows[model.highlight] : nil
        let outcome: CommandOutcome
        switch CommandSuggestions.choice(for: command, row: row) {
        case .fill(let verb):
            model.text = verb.rawValue + " "
            return
        case .add(let query):
            outcome = runner.run(.add, query: query, book: nil, location: nil)
        case .run(let verb, let book, let location):
            outcome = runner.run(verb, query: command.query, book: book, location: location)
        case .nothing:
            return
        }
        switch outcome {
        case .close: controller.hide()
        case .message(let text): model.message = text
        case .hint(let text): model.hint = text
        }
    }
}

private struct RowView: View {
    let row: CommandRow
    let highlighted: Bool

    var body: some View {
        HStack(spacing: 8) {
            content
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .background(highlighted ? Color.accentColor.opacity(0.18) : .clear,
                    in: RoundedRectangle(cornerRadius: 7))
    }

    @ViewBuilder private var content: some View {
        switch row {
        case .verb(let verb):
            Text(verb.rawValue).font(.literata(size: 16))
            Text(Self.help(verb)).foregroundStyle(Color.rememberSecondaryText)
        case .book(let book):
            Text(book.displayTitle).font(.literata(size: 16)).lineLimit(1)
            if !book.author.isEmpty {
                Text(book.author).foregroundStyle(Color.rememberSecondaryText).lineLimit(1)
            }
        case .mark(let match):
            Text(match.text).font(.literata(size: 16)).lineLimit(1)
        case .noMatch:
            Text(row.text ?? "").font(.literata(size: 16)).lineLimit(1)
            Text("↩ add it").foregroundStyle(Color.rememberSecondaryText)
        }
    }

    private static func help(_ verb: CommandVerb) -> String {
        switch verb {
        case .add: "a book or series"
        case .write: "a new entry"
        case .remember: "open a book's notes"
        case .finish: "a book and review it"
        case .mark: "where I stopped, without writing"
        }
    }
}
