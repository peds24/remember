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

    init(services: AppServices) {
        self.services = services
    }

    var isVisible: Bool { panel?.isVisible ?? false }

    func show() {
        let panel = panel ?? makePanel()
        model.reset()
        panel.moveToPointerScreen()
        panel.makeKeyAndOrderFront(nil)
    }

    func hide() {
        panel?.orderOut(nil)
    }

    func toggle() {
        isVisible ? hide() : show()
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
