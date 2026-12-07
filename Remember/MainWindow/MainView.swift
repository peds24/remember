import KeyboardShortcuts
import RememberKit
import SwiftUI

/// The main window: sidebar, binder tabs, and whatever's selected.
struct MainView: View {
    @Environment(Navigator.self) private var navigator

    var body: some View {
        NavigationSplitView {
            SidebarView()
                .navigationSplitViewColumnWidth(min: 200, ideal: 240)
        } detail: {
            VStack(spacing: 0) {
                BinderTabsView()
                detail.frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .background(Color.rememberBackground)
        }
        .sheet(item: Binding(get: { navigator.pendingExit }, set: { _ in })) { pending in
            StoppedAtSheet(pending: pending)
                .interactiveDismissDisabled()
        }
    }

    @ViewBuilder private var detail: some View {
        switch navigator.selection {
        case .none: EmptyStateView()
        case .book(let id): BookOverviewView(id: id).id(id)
        case .entry(let id): EntryDetailView(id: id).id(id)
        case .add(let query): AddBookView(query: query).id(query)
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
