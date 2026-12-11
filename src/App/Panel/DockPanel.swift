import AppKit
import LazyDockCore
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

/// Hosting view that reacts to the very first click, even when another app is active,
/// and reports every pointer move over the dock window (even while another app is active).
final class FirstMouseHostingView<Content: View>: NSHostingView<Content> {
    var onPointer: () -> Void = {}
    private var pointerArea: NSTrackingArea?

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let pointerArea { removeTrackingArea(pointerArea) }
        let area = NSTrackingArea(rect: .zero, options: [.mouseMoved, .mouseEnteredAndExited, .activeAlways, .inVisibleRect],
                                  owner: self, userInfo: nil)
        addTrackingArea(area)
        pointerArea = area
    }

    override func mouseMoved(with event: NSEvent) { super.mouseMoved(with: event); onPointer() }
    override func mouseEntered(with event: NSEvent) { super.mouseEntered(with: event); onPointer() }
    override func mouseExited(with event: NSEvent) { super.mouseExited(with: event); onPointer() }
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

/// Invisible handle on one corner of the dock. Drag it out to grow the dock, in to shrink it,
/// like resizing any window; the opposite corner stays put.
struct ResizeHandle: NSViewRepresentable {
    let corner: DockCorner
    let model: DockModel

    func makeNSView(context: Context) -> ResizeHandleView { ResizeHandleView(corner: corner, model: model) }

    func updateNSView(_ view: ResizeHandleView, context: Context) {}
}

final class ResizeHandleView: NSView {
    private let corner: DockCorner
    private weak var model: DockModel?
    private var startMouse: NSPoint = .zero
    private var startIconSize: Double = 0
    private var startWindowSize: CGSize = .zero

    init(corner: DockCorner, model: DockModel) {
        self.corner = corner
        self.model = model
        super.init(frame: .zero)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("ResizeHandleView is built in code only") }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func resetCursorRects() {
        addCursorRect(bounds, cursor: cursor)
    }

    private var cursor: NSCursor {
        guard #available(macOS 15, *) else { return .crosshair }
        let position: NSCursor.FrameResizePosition = switch corner {
        case .topLeft: .topLeft
        case .topRight: .topRight
        case .bottomLeft: .bottomLeft
        case .bottomRight: .bottomRight
        }
        return NSCursor.frameResize(position: position, directions: .all)
    }

    override func mouseDown(with event: NSEvent) {
        guard let model, let window else { return }
        startMouse = NSEvent.mouseLocation
        startIconSize = model.iconSize
        startWindowSize = window.frame.size
        model.resizeAnchor = corner.opposite
    }

    override func mouseDragged(with event: NSEvent) {
        guard let model else { return }
        let now = NSEvent.mouseLocation
        let drag = CGVector(dx: now.x - startMouse.x, dy: now.y - startMouse.y)
        let ratio = DockGeometry.resizeRatio(start: startWindowSize, drag: drag, from: corner)
        let size = DockGeometry.clampedIconSize((startIconSize * ratio).rounded())
        if size != model.iconSize { model.iconSize = size }
    }

    /// Let the last resize land with the corner anchor, then go back to growing from the top-left.
    override func mouseUp(with event: NSEvent) {
        DispatchQueue.main.async { [weak self] in
            MainActor.assumeIsolated {
                self?.model?.resizeAnchor = .topLeft
                (self?.window as? DockPanel)?.onDragEnded()
            }
        }
    }
}
