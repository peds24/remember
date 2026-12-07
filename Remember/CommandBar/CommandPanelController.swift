import AppKit
import RememberKit
import SwiftUI

/// What the bar shows. Reset each time it opens.
@MainActor
@Observable
final class CommandBarModel {
    var text = ""
    var highlight = 0
    /// A `mark` result, shown in place of the suggestions.
    var message: String?
    /// "type the page: …", shown under the field.
    var hint: String?
    /// Bumped on every show, so the view puts the cursor back in the field.
    var shown = 0
    /// How many rows the view is showing, for ↑ and ↓.
    var rowCount = 0

    func move(_ offset: Int) {
        guard message == nil, rowCount > 0 else { return }
        highlight = min(max(highlight + offset, 0), rowCount - 1)
    }

    func reset() {
        text = ""
        highlight = 0
        message = nil
        hint = nil
        shown += 1
    }
}

/// Owns the command bar's panel. The panel is made on the first show.
@MainActor
final class CommandPanelController {
    unowned let services: AppServices
    let model = CommandBarModel()
    private var panel: CommandPanel?
    private var keyMonitor: Any?

    init(services: AppServices) {
        self.services = services
    }

    var isVisible: Bool { panel?.isVisible ?? false }

    func show() {
        let panel = panel ?? makePanel()
        model.reset()
        panel.moveToPointerScreen()
        panel.makeKeyAndOrderFront(nil)
        watchKeys()
    }

    func hide() {
        panel?.orderOut(nil)
    }

    func toggle() {
        isVisible ? hide() : show()
    }

    /// Esc, ↑ and ↓ are caught before the text field's editor, which would
    /// otherwise take them. After a mark's message, any key closes the bar.
    private func watchKeys() {
        guard keyMonitor == nil else { return }
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, let panel, event.window === panel, panel.isVisible else { return event }
            if model.message != nil {
                hide()
                return nil
            }
            switch event.keyCode {
            case 53: hide()
            case 126: model.move(-1)
            case 125: model.move(1)
            default: return event
            }
            return nil
        }
    }

    private func makePanel() -> CommandPanel {
        let panel = CommandPanel()
        let root = CommandBarView(model: model, controller: self)
            .environment(\.services, services)
            .environment(services.navigator)
        panel.contentView = NSHostingView(rootView: root)
        self.panel = panel
        return panel
    }
}
