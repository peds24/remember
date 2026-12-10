import RememberKit
import SwiftUI

@main
struct RememberApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        Window("Remember", id: "main") {
            if let services = appDelegate.services {
                MainView()
                    .modelContainer(services.container)
                    .environment(services.navigator)
                    .environment(\.services, services)
            }
        }
        .defaultLaunchBehavior(.suppressed)
        .commands {
            CommandGroup(after: .newItem) {
                Button("Add Book…") {
                    guard let services = appDelegate.services else { return }
                    services.showMainWindow()
                    services.navigator.openAdd()
                }
                .keyboardShortcut("n")
            }
            CommandGroup(before: .sidebar) {
                Button("Where You Left Off") {
                    guard let services = appDelegate.services else { return }
                    services.showMainWindow()
                    services.navigator.navigate(to: .none)
                }
                .keyboardShortcut("0")
            }
        }
        #if DEBUG
        .commands { DebugCommands(services: appDelegate.services) }
        #endif

        #if DEBUG
        Window("Add by Code", id: "debug-add-code") {
            DebugAddByCodeView(services: appDelegate.services)
        }
        .windowResizability(.contentSize)
        .defaultLaunchBehavior(.suppressed)
        #endif

        Settings {
            if let services = appDelegate.services {
                SettingsView()
                    .modelContainer(services.container)
                    .environment(services.navigator)
                    .environment(\.services, services)
            }
        }

        MenuBarExtra {
            if let services = appDelegate.services {
                MenuBarItems(services: services)
            }
        } label: {
            MenuBarLabel(services: appDelegate.services)
        }
        .menuBarExtraStyle(.menu)
    }
}

/// The menu bar icon. It's built at launch, so it hands SwiftUI's
/// `openWindow` to `AppServices`.
private struct MenuBarLabel: View {
    let services: AppServices?
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Image(systemName: "book.closed")
            .onAppear {
                services?.openMainWindow = { openWindow(id: "main") }
            }
    }
}

private struct MenuBarItems: View {
    let services: AppServices
    @Environment(\.openSettings) private var openSettings

    var body: some View {
        Button("Open Remember") { services.showMainWindow() }
        Button("Settings…") {
            NSApp.activate()
            openSettings()
        }
        Divider()
        Button("Quit") { NSApp.terminate(nil) }
    }
}
