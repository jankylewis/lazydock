import AppKit
import SwiftUI

/// The floating, borderless dock window. It sits at the Dock's own window level,
/// on every Space and over full-screen apps, and never takes focus from your app.
final class DockPanel: NSPanel {
    /// Called after the user lets go of a drag, to snap, clamp and save.
    var onDragEnded: () -> Void = {}

    init() {
        super.init(contentRect: NSRect(x: 0, y: 0, width: 64, height: 240),
                   styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.dockWindow)))
        collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
        hidesOnDeactivate = false
        isMovable = true
        isMovableByWindowBackground = false
        becomesKeyOnlyIfNeeded = true
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

/// Hosting view that reacts to the very first click, even when another app is active.
final class FirstMouseHostingView<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

/// The parts of the dock you grab to move it: the grip and the dock's own
/// background (any spot that is not an icon). Right-click shows the dock menu.
struct DragArea: NSViewRepresentable {
    var showsGrip: Bool
    var vertical: Bool
    var canDrag: Bool
    var menu: () -> NSMenu

    func makeNSView(context: Context) -> DragAreaView { DragAreaView() }

    func updateNSView(_ view: DragAreaView, context: Context) {
        view.showsGrip = showsGrip
        view.vertical = vertical
        view.canDrag = canDrag
        view.menuProvider = menu
        view.needsDisplay = true
        view.window?.invalidateCursorRects(for: view)
    }
}

final class DragAreaView: NSView {
    var showsGrip = false
    var vertical = true
    var canDrag = true
    var menuProvider: (() -> NSMenu)?

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    /// The window server moves the window, across displays too, until mouse-up.
    override func mouseDown(with event: NSEvent) {
        guard canDrag, let window else { return }
        window.performDrag(with: event)
        (window as? DockPanel)?.onDragEnded()
    }

    override func menu(for event: NSEvent) -> NSMenu? { menuProvider?() }

    override func resetCursorRects() {
        if canDrag { addCursorRect(bounds, cursor: .openHand) }
    }

    override func draw(_ dirtyRect: NSRect) {
        guard showsGrip else { return }
        let bar = vertical
            ? NSRect(x: bounds.midX - 10, y: bounds.midY - 2, width: 20, height: 4)
            : NSRect(x: bounds.midX - 2, y: bounds.midY - 10, width: 4, height: 20)
        NSColor.white.withAlphaComponent(0.55).setFill()
        NSBezierPath(roundedRect: bar, xRadius: 2, yRadius: 2).fill()
    }
}
