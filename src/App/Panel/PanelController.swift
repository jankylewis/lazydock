import AppKit
import Combine
import LazyDockCore
import SwiftUI

/// Places the dock: free position on any display, remembered per display,
/// snapped to an edge when dropped close to it, never left off-screen.
@MainActor
final class PanelController {
    private let panel = DockPanel()
    private let model: DockModel
    private let hover = DockHover()
    private var pointerMonitors: [Any] = []
    private let hosting: FirstMouseHostingView<DockView>
    private let defaults = UserDefaults.standard
    private var cancellables: Set<AnyCancellable> = []
    private var observers: [NSObjectProtocol] = []
    private var settleWork: DispatchWorkItem?
    /// True while we move the window ourselves, so our own moves are not taken as user drags.
    private var placing = false
    /// See-through room around the bar when the window was last placed (it changes with magnification).
    private var placedInsets = NSEdgeInsets()

    private static let lastDisplayKey = "lastDisplay"

    init(model: DockModel, menu: @escaping () -> NSMenu) {
        self.model = model
        hosting = FirstMouseHostingView(rootView: DockView(model: model, hover: hover, settingsMenu: menu))
        panel.contentView = hosting
        panel.acceptsMouseMovedEvents = true
        hosting.onPointer = { [weak self] in self?.trackPointer() }
        // Moves over other apps (and over the see-through room) arrive here; no permission needed.
        if let monitor = NSEvent.addGlobalMonitorForEvents(matching: [.mouseMoved, .leftMouseDragged], handler: { [weak self] _ in
            MainActor.assumeIsolated { self?.trackPointer() }
        }) { pointerMonitors.append(monitor) }
        panel.onDragEnded = { [weak self] in self?.scheduleSettle() }
        model.objectWillChange
            .sink { [weak self] _ in DispatchQueue.main.async { self?.fitToContent() } }
            .store(in: &cancellables)
        observers.append(NotificationCenter.default.addObserver(
            forName: NSWindow.didMoveNotification, object: panel, queue: .main
        ) { [weak self] _ in MainActor.assumeIsolated { self?.panelDidMove() } })
        // A display was plugged in, unplugged or rearranged.
        observers.append(NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main
        ) { [weak self] _ in MainActor.assumeIsolated { self?.restorePosition() } })
    }

    func show() {
        panel.setContentSize(hosting.fittingSize)
        placedInsets = model.barInsets
        restorePosition()
        panel.orderFrontRegardless()
    }

    /// Forget the saved spot on the dock's current display and go back to the default spot.
    func resetPosition() {
        guard let screen = panel.screen ?? NSScreen.main else { return }
        defaults.removeObject(forKey: Self.key(for: screen))
        restorePosition(on: screen)
    }

    // MARK: Placement

    /// Grow or shrink with the content, keeping the bar's anchor corner fixed
    /// (top-left normally, the opposite corner while you drag a corner).
    /// Everything is placed by the visible bar, never by the see-through room around it.
    private func fitToContent() {
        let insets = model.barInsets
        let size = hosting.fittingSize
        let barSize = CGSize(width: size.width - insets.left - insets.right,
                             height: size.height - insets.top - insets.bottom)
        let bar = Self.bar(in: panel.frame, insets: placedInsets)
        guard barSize != bar.size || !Self.same(insets, placedInsets) else { return }
        placeBar(DockGeometry.anchored(bar, newSize: barSize, keeping: model.resizeAnchor), on: panel.screen, snap: false)
    }

    /// Put the dock on the last display it was on (or the main one if that display is gone).
    private func restorePosition(on preferred: NSScreen? = nil) {
        guard let screen = preferred ?? lastScreen() ?? NSScreen.main ?? NSScreen.screens.first else { return }
        let offset = savedOffset(on: screen) ?? DockGeometry.defaultTopLeftOffset
        let size = Self.bar(in: panel.frame, insets: placedInsets).size
        placeBar(DockGeometry.frame(topLeftOffset: offset, size: size, on: screen.frame), on: screen, snap: false)
    }

    private func panelDidMove() {
        guard !placing else { return }
        scheduleSettle()
    }

    /// Settle once the mouse button is up, never in the middle of a drag.
    private func scheduleSettle() {
        settleWork?.cancel()
        let work = DispatchWorkItem { [weak self] in
            MainActor.assumeIsolated {
                if NSEvent.pressedMouseButtons != 0 { self?.scheduleSettle() } else { self?.settleAfterDrag() }
            }
        }
        settleWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15, execute: work)
    }

    /// The dock is on whichever display holds most of its window; settle it there and remember.
    private func settleAfterDrag() {
        guard let screen = panel.screen ?? NSScreen.main else { return }
        placeBar(Self.bar(in: panel.frame, insets: placedInsets), on: screen, snap: true)
        save(on: screen)
    }

    /// Keep the bar on screen (snapped when dropped), then wrap the window around it.
    private func placeBar(_ bar: CGRect, on screen: NSScreen?, snap: Bool) {
        guard let screen = screen ?? NSScreen.main else { return }
        var target = bar
        target.origin = snap
            ? DockGeometry.settledOrigin(of: bar, in: screen.visibleFrame)
            : DockGeometry.clampedOrigin(of: bar, in: screen.visibleFrame)
        let insets = model.barInsets
        let frame = CGRect(x: target.minX - insets.left, y: target.minY - insets.bottom,
                           width: target.width + insets.left + insets.right,
                           height: target.height + insets.top + insets.bottom)
        placing = true
        panel.setFrame(frame, display: true, animate: snap && frame.origin != panel.frame.origin)
        placing = false
        placedInsets = insets
    }

    private static func bar(in window: CGRect, insets: NSEdgeInsets) -> CGRect {
        CGRect(x: window.minX + insets.left, y: window.minY + insets.bottom,
               width: window.width - insets.left - insets.right,
               height: window.height - insets.top - insets.bottom)
    }

    private static func same(_ a: NSEdgeInsets, _ b: NSEdgeInsets) -> Bool {
        a.top == b.top && a.left == b.left && a.bottom == b.bottom && a.right == b.right
    }

    // MARK: Magnification pointer

    /// Magnify while the pointer is on the bar, keep magnifying while it stays inside the dock
    /// window (over the enlarged icons), stop as soon as it is anywhere else.
    private func trackPointer() {
        let mouse = NSEvent.mouseLocation
        let bar = Self.bar(in: panel.frame, insets: placedInsets)
        let inBar = bar.contains(mouse)
        let stillOver = hover.location != nil && panel.frame.contains(mouse)
        guard inBar || stillOver else {
            if hover.location != nil { withAnimation(.easeOut(duration: 0.2)) { hover.location = nil } }
            return
        }
        // Bar coordinates, y down, like the SwiftUI layout.
        hover.location = CGPoint(x: mouse.x - bar.minX, y: bar.maxY - mouse.y)
    }

    // MARK: Per-display memory

    private func save(on screen: NSScreen) {
        let offset = DockGeometry.topLeftOffset(of: Self.bar(in: panel.frame, insets: placedInsets), on: screen.frame)
        defaults.set([offset.x, offset.y], forKey: Self.key(for: screen))
        defaults.set(Self.displayID(screen), forKey: Self.lastDisplayKey)
    }

    private func savedOffset(on screen: NSScreen) -> CGPoint? {
        guard let pair = defaults.array(forKey: Self.key(for: screen)) as? [Double], pair.count == 2 else { return nil }
        return CGPoint(x: pair[0], y: pair[1])
    }

    private func lastScreen() -> NSScreen? {
        guard let id = defaults.string(forKey: Self.lastDisplayKey) else { return nil }
        return NSScreen.screens.first { Self.displayID($0) == id }
    }

    private static func key(for screen: NSScreen) -> String { "position." + displayID(screen) }

    /// Stable id of a display: survives re-plugging and rearranging, unlike the display number.
    private static func displayID(_ screen: NSScreen) -> String {
        let number = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber
        guard let number,
              let uuid = CGDisplayCreateUUIDFromDisplayID(number.uint32Value)?.takeRetainedValue(),
              let text = CFUUIDCreateString(nil, uuid) as String?
        else { return screen.localizedName }
        return text
    }
}
