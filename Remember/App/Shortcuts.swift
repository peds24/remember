import KeyboardShortcuts

extension KeyboardShortcuts.Name {
    /// Opens and closes the command bar. ⌃⌥R by default.
    static let toggleCommandBar = Self("toggleCommandBar", initial: .init(.r, modifiers: [.control, .option]))
}
