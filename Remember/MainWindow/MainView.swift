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
                    .overlay(alignment: .top) { errorBanner }
            }
            .background(Color.rememberBackground)
        }
        .sheet(item: Binding(get: { navigator.pendingExit }, set: { _ in })) { pending in
            StoppedAtSheet(pending: pending)
                .interactiveDismissDisabled()
        }
        .sheet(isPresented: Binding(get: { navigator.scannerOpen },
                                    set: { if !$0 { navigator.closeScanner() } })) {
            ScanSheet()
        }
    }

    /// A command's error, when nothing else on screen shows it. The overviews
    /// and the entry footer show their own.
    @ViewBuilder private var errorBanner: some View {
        switch navigator.selection {
        case .none, .add:
            if let message = navigator.lastError?.errorDescription {
                Text(message)
                    .font(.callout)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 8))
                    .padding(.top, 12)
            }
        default:
            EmptyView()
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
