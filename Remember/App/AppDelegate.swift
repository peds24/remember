import AppKit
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
        if let loadError { showBrokenStoreAlert(loadError) }
    }

    /// The store is never touched. Both buttons quit.
    @MainActor
    private func showBrokenStoreAlert(_ error: Error) {
        let storeURL = ModelContainerFactory.storeURL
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
        services?.showMainWindow()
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
