import AppKit
import RememberKit
import SwiftUI

/// The bar's text field. Once the first word is a command, it's drawn in the
/// accent color in the system font, and the title after it stays in
/// Literata, so the two read apart.
struct CommandField: NSViewRepresentable {
    @Binding var text: String
    let placeholder: String
    /// Bumped to put the cursor back in the field.
    let focusToken: Int
    let onSubmit: () -> Void

    static let size: CGFloat = 22
    static var titleFont: NSFont { NSFont(name: "Literata", size: size) ?? .systemFont(ofSize: size) }
    static var commandFont: NSFont { .systemFont(ofSize: size - 2, weight: .medium) }

    func makeNSView(context: Context) -> NSTextField {
        let field = NSTextField()
        field.isBordered = false
        field.drawsBackground = false
        field.focusRingType = .none
        field.font = Self.titleFont
        field.usesSingleLineMode = true
        field.cell?.isScrollable = true
        field.allowsEditingTextAttributes = true
        field.placeholderAttributedString = NSAttributedString(string: placeholder, attributes: [
            .font: Self.titleFont, .foregroundColor: NSColor.placeholderTextColor,
        ])
        field.delegate = context.coordinator
        return field
    }

    func updateNSView(_ field: NSTextField, context: Context) {
        context.coordinator.parent = self
        if field.stringValue != text {
            field.stringValue = text
            if let editor = field.currentEditor() as? NSTextView {
                editor.setSelectedRange(NSRange(location: (text as NSString).length, length: 0))
            }
        }
        Self.style(field)
        if context.coordinator.focusToken != focusToken {
            context.coordinator.focusToken = focusToken
            DispatchQueue.main.async {
                field.window?.makeFirstResponder(field)
                // The field editor exists only now. Style it so an empty
                // field's cursor matches the Literata placeholder.
                Self.style(field)
            }
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

    /// Colors the command word, in the field editor while typing so the
    /// cursor stays put.
    static func style(_ field: NSTextField) {
        let string = field.stringValue
        let whole = NSRange(location: 0, length: (string as NSString).length)
        let title: [NSAttributedString.Key: Any] = [.font: titleFont, .foregroundColor: NSColor.labelColor]
        let command: [NSAttributedString.Key: Any] = [.font: commandFont, .foregroundColor: NSColor.controlAccentColor]
        let commandRange = CommandParser.verbRange(in: string).map { NSRange($0, in: string) }

        if let editor = field.currentEditor() as? NSTextView, let storage = editor.textStorage {
            storage.beginEditing()
            storage.setAttributes(title, range: whole)
            if let commandRange { storage.addAttributes(command, range: commandRange) }
            storage.endEditing()
            editor.typingAttributes = title
            editor.insertionPointColor = .labelColor
        } else {
            let styled = NSMutableAttributedString(string: string, attributes: title)
            if let commandRange { styled.addAttributes(command, range: commandRange) }
            field.attributedStringValue = styled
        }
    }

    final class Coordinator: NSObject, NSTextFieldDelegate {
        var parent: CommandField
        var focusToken = -1

        init(parent: CommandField) {
            self.parent = parent
        }

        func controlTextDidChange(_ notification: Notification) {
            guard let field = notification.object as? NSTextField else { return }
            parent.text = field.stringValue
            CommandField.style(field)
        }

        func control(_ control: NSControl, textView: NSTextView, doCommandBy selector: Selector) -> Bool {
            if selector == #selector(NSResponder.insertNewline(_:)) {
                parent.onSubmit()
                return true
            }
            return false
        }
    }
}
