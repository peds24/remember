import KeyboardShortcuts
import RememberKit
import SwiftUI

/// The main window. Step 5 adds the sidebar, tabs, and detail views.
struct MainView: View {
    var body: some View {
        NavigationSplitView {
            List {}
        } detail: {
            EmptyStateView()
        }
    }
}

private struct EmptyStateView: View {
    var body: some View {
        let shortcut = KeyboardShortcuts.getShortcut(for: .toggleCommandBar)?.description ?? "the shortcut"
        Text("Press \(shortcut) and type add")
            .font(.literata(size: 17))
            .foregroundStyle(Color.rememberSecondaryText)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color.rememberBackground)
    }
}
