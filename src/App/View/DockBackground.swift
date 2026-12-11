import AppKit
import SwiftUI

/// The dock's glass: Apple's Liquid Glass on macOS 26+, frosted HUD material before.
/// Always "active", so it stays see-through while another app has focus
/// (an inactive material turns flat and dark, which is how the first version looked black).
struct DockBackground: NSViewRepresentable {
    var cornerRadius: Double

    func makeNSView(context: Context) -> NSView {
        if #available(macOS 26, *) {
            let glass = NSGlassEffectView()
            glass.cornerRadius = cornerRadius
            return glass
        }
        let effect = NSVisualEffectView()
        effect.material = .hudWindow
        effect.blendingMode = .behindWindow
        effect.state = .active
        effect.wantsLayer = true
        effect.layer?.cornerRadius = cornerRadius
        effect.layer?.masksToBounds = true
        effect.layer?.borderWidth = 0.5
        effect.layer?.borderColor = NSColor.white.withAlphaComponent(0.25).cgColor
        return effect
    }

    func updateNSView(_ view: NSView, context: Context) {
        if #available(macOS 26, *), let glass = view as? NSGlassEffectView {
            glass.cornerRadius = cornerRadius
        } else {
            view.layer?.cornerRadius = cornerRadius
        }
    }
}

/// Where the pointer is over the dock bar (bar coordinates, y down), shared by every tile
/// for the magnification wave. nil when the pointer is away from the dock.
final class DockHover: ObservableObject {
    @Published var location: CGPoint?
}
