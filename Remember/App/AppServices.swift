import AppKit
import RememberKit
import SwiftData
import SwiftUI

/// Creates and owns the app's shared objects.
@MainActor
final class AppServices: NavigatorHost, CommandRunnerHost {
    let container: ModelContainer
    let library: Library
    let navigator: Navigator
    let credentials: any CredentialStore
    let http: any HTTPClient
    let lookup: LookupService
    let refresher: IssueListRefresher

    lazy var panelController = CommandPanelController(services: self)
    lazy var commandRunner = CommandRunner(navigator: navigator, host: self)

    /// Set by the menu bar label, which can reach SwiftUI's `openWindow`.
    var openMainWindow: (() -> Void)?

    static func load() -> Result<AppServices, Error> {
        Result {
            #if DEBUG
            // UI tests start from an empty library every launch.
            if let index = CommandLine.arguments.firstIndex(of: "-uiStorePath"),
               CommandLine.arguments.indices.contains(index + 1) {
                // UI tests that need a store on disk: relaunching (check 9)
                // and a broken store (check 18).
                let url = URL(fileURLWithPath: CommandLine.arguments[index + 1])
                return AppServices(container: try ModelContainerFactory.make(at: url))
            }
            if CommandLine.arguments.contains("-uiTesting") {
                return AppServices(container: try ModelContainerFactory.make(inMemory: true))
            }
            #endif
            return AppServices(container: try ModelContainerFactory.make(at: storeURL))
        }
    }

    /// Debug builds keep their own store, so testing never touches my notes.
    static var storeURL: URL {
        #if DEBUG
        if let index = CommandLine.arguments.firstIndex(of: "-uiStorePath"),
           CommandLine.arguments.indices.contains(index + 1) {
            return URL(fileURLWithPath: CommandLine.arguments[index + 1])
        }
        return ModelContainerFactory.storeURL(fileName: "Remember-Debug.store")
        #else
        return ModelContainerFactory.storeURL
        #endif
    }

    private init(container: ModelContainer) {
        self.container = container
        library = Library(context: container.mainContext)
        navigator = Navigator(library: library)
        #if DEBUG
        // UI tests never read or write my real keychain items.
        credentials = CommandLine.arguments.contains("-uiTesting")
            ? InMemoryCredentialStore() : KeychainCredentialStore()
        #else
        credentials = KeychainCredentialStore()
        #endif
        http = URLSessionHTTPClient()
        lookup = LookupService(http: http, credentials: credentials)
        refresher = IssueListRefresher(library: library, lookup: lookup)
        navigator.host = self
    }

    // MARK: Main window

    /// A visible window from `Window(id: "main")`. SwiftUI names its window
    /// with that prefix (manual check 11).
    var isMainWindowVisible: Bool {
        NSApp.windows.contains { $0.isVisible && Self.isMain($0) }
    }

    func showMainWindow() {
        NSApp.activate()
        if let openMainWindow {
            openMainWindow()
        } else {
            NSApp.windows.first(where: Self.isMain)?.makeKeyAndOrderFront(nil)
        }
    }

    func hidePanel() {
        panelController.hide()
    }

    func replyToTerminate(_ shouldQuit: Bool) {
        NSApp.reply(toApplicationShouldTerminate: shouldQuit)
    }

    private static func isMain(_ window: NSWindow) -> Bool {
        window.identifier?.rawValue.hasPrefix("main") ?? false
    }
}

extension EnvironmentValues {
    @Entry var services: AppServices?
}
