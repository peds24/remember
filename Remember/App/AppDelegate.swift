import AppKit
import KeyboardShortcuts
import os
import RememberKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    /// Nil when the store couldn't be opened. The alert is up and every
    /// scene is empty.
    let services: AppServices?
    private let loadError: Error?

    @MainActor
    override init() {
        switch AppServices.load() {
        case .success(let services):
            self.services = services
            loadError = nil
        case .failure(let error):
            services = nil
            loadError = error
        }
        super.init()
    }

    @MainActor
    func applicationWillFinishLaunching(_ notification: Notification) {
        AppFonts.register()
        #if DEBUG
        // UI tests can force an appearance (check 13).
        if let index = CommandLine.arguments.firstIndex(of: "-uiAppearance"),
           CommandLine.arguments.indices.contains(index + 1) {
            NSApp.appearance = NSAppearance(named: CommandLine.arguments[index + 1] == "dark" ? .darkAqua : .aqua)
        }
        #endif
        if let loadError { showBrokenStoreAlert(loadError) }
    }

    /// Opening from the Dock or Finder shows the command bar. A launch at
    /// login starts hidden, with only the hotkey and the menu bar icon.
    @MainActor
    func applicationDidFinishLaunching(_ notification: Notification) {
        let launchedAtLogin = NSAppleEventManager.shared().currentAppleEvent?
            .paramDescriptor(forKeyword: keyAEPropData)?.enumCodeValue == keyAELaunchedAsLogInItem
        Logger(subsystem: "Remember", category: "launch")
            .notice("launchedAtLogin = \(launchedAtLogin, privacy: .public)")
        guard let services else { return }
        KeyboardShortcuts.onKeyUp(for: .toggleCommandBar) { [services] in
            services.panelController.toggle()
        }
        if !launchedAtLogin { services.panelController.show() }
    }

    /// The store is never touched. Both buttons quit.
    @MainActor
    private func showBrokenStoreAlert(_ error: Error) {
        let storeURL = AppServices.storeURL
        let alert = NSAlert()
        alert.alertStyle = .critical
        alert.messageText = "Remember couldn't open your notes"
        alert.informativeText = "\(error.localizedDescription)\n\n\(storeURL.path)"
        alert.addButton(withTitle: "Show in Finder")
        alert.addButton(withTitle: "Quit")
        if alert.runModal() == .alertFirstButtonReturn {
            NSWorkspace.shared.activateFileViewerSelecting([storeURL])
        }
        NSApp.terminate(nil)
    }

    @MainActor
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        guard let services else { return false }
        if services.isMainWindowVisible {
            NSApp.activate()
        } else {
            services.panelController.show()
        }
        return false
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    @MainActor
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard let services else { return .terminateNow }
        try? services.library.save()
        if Self.isSessionEnding { return .terminateNow }
        switch services.navigator.requestExit(for: .quit) {
        case .allowed: return .terminateNow
        case .blocked: return .terminateLater
        case .dropped: return .terminateCancel
        }
    }

    @MainActor
    func applicationWillTerminate(_ notification: Notification) {
        try? services?.library.save()
    }

    /// Logout, restart, or shutdown: don't block, the entry is handled like
    /// a crash.
    private static var isSessionEnding: Bool {
        let reason = NSAppleEventManager.shared().currentAppleEvent?
            .attributeDescriptor(forKeyword: kAEQuitReason)?.enumCodeValue
        let ending: [AEEventClass] = [kAELogOut, kAEReallyLogOut, kAEShowRestartDialog, kAERestart,
                                      kAEShowShutdownDialog, kAEShutDown]
        return reason.map { ending.contains($0) } ?? false
    }
}
