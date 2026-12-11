import AppKit
import Combine
import LazyDockCore

/// Places the dock: free position on any display, remembered per display,
/// snapped to an edge when dropped close to it, never left off-screen.
@MainActor
final class PanelController {
    private let panel = DockPanel()
    private let model: DockModel
    private let hosting: FirstMouseHostingView<DockView>
    private let defaults = UserDefaults.standard
    private var cancellables: Set<AnyCancellable> = []
    private var observers: [NSObjectProtocol] = []
    private var settleWork: DispatchWorkItem?
    /// True while we move the window ourselves, so our own moves are not taken as user drags.
    private var placing = false

    private static let lastDisplayKey = "lastDisplay"

    init(model: DockModel, menu: @escaping () -> NSMenu) {
        self.model = model
        hosting = FirstMouseHostingView(rootView: DockView(model: model, settingsMenu: menu))
        panel.contentView = hosting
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

    /// Grow or shrink with the content, keeping the anchor corner fixed
    /// (top-left normally, the opposite corner while you drag a corner).
    private func fitToContent() {
        let size = hosting.fittingSize
        guard size != panel.frame.size else { return }
        place(DockGeometry.anchored(panel.frame, newSize: size, keeping: model.resizeAnchor), on: panel.screen, snap: false)
    }

    /// Put the dock on the last display it was on (or the main one if that display is gone).
    private func restorePosition(on preferred: NSScreen? = nil) {
        guard let screen = preferred ?? lastScreen() ?? NSScreen.main ?? NSScreen.screens.first else { return }
        let offset = savedOffset(on: screen) ?? DockGeometry.defaultTopLeftOffset
        let frame = DockGeometry.frame(topLeftOffset: offset, size: panel.frame.size, on: screen.frame)
        place(frame, on: screen, snap: false)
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

    /// The window is on whichever display holds most of it; settle it there and remember.
    private func settleAfterDrag() {
        guard let screen = panel.screen ?? NSScreen.main else { return }
        place(panel.frame, on: screen, snap: true)
        save(on: screen)
    }

    private func place(_ frame: CGRect, on screen: NSScreen?, snap: Bool) {
        guard let screen = screen ?? NSScreen.main else { return }
        var target = frame
        target.origin = snap
            ? DockGeometry.settledOrigin(of: frame, in: screen.visibleFrame)
            : DockGeometry.clampedOrigin(of: frame, in: screen.visibleFrame)
        placing = true
        panel.setFrame(target, display: true, animate: snap && target.origin != frame.origin)
        placing = false
    }

    // MARK: Per-display memory

    private func save(on screen: NSScreen) {
        let offset = DockGeometry.topLeftOffset(of: panel.frame, on: screen.frame)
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
