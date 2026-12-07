import AppKit

/// The command bar's window. It takes typing without pulling focus away from
/// the app I'm in, floats on whichever Space I'm on, and hides on Esc or
/// when it loses focus.
final class CommandPanel: NSPanel {
    /// The card is 600 pt wide. The rest is room for its shadow and up to
    /// five rows; the clear parts let clicks through.
    static let size = NSSize(width: 640, height: 420)

    init() {
        super.init(contentRect: NSRect(origin: .zero, size: Self.size),
                   styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        isFloatingPanel = true
        level = .floating
        hidesOnDeactivate = false
        becomesKeyOnlyIfNeeded = false
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        isReleasedWhenClosed = false
    }

    override var canBecomeKey: Bool { true }

    override func resignKey() {
        super.resignKey()
        orderOut(nil)
    }

    override func cancelOperation(_ sender: Any?) {
        orderOut(nil)
    }

    /// Centered, near the top of the screen the pointer is on.
    func moveToPointerScreen() {
        let pointer = NSEvent.mouseLocation
        guard let screen = NSScreen.screens.first(where: { NSMouseInRect(pointer, $0.frame, false) })
            ?? NSScreen.main else { return }
        let visible = screen.visibleFrame
        let top = visible.maxY - visible.height / 6
        setFrameOrigin(NSPoint(x: visible.midX - Self.size.width / 2, y: top - Self.size.height))
    }
}
