import LazyDockCore
import SwiftUI

/// The dock bar, in Apple's order: pinned | running | separator | minimized windows | Trash.
/// Vertical or horizontal; the whole bar resizes to its content.
struct DockView: View {
    static let space = "dock"

    @ObservedObject var model: DockModel
    @StateObject private var hover = DockHover()
    let settingsMenu: () -> NSMenu

    private var size: Double { model.iconSize }
    private var cornerRadius: Double { max(10, size * 0.6) }
    private var inset: Double { max(5, size * 0.35) }
    /// Clear room on the open side, so magnified and bouncing icons are not cut off.
    private var outerRoom: Double { max(size * 0.45, model.magnify ? model.largeSize - size + 6 : 0) }

    var body: some View {
        let spacing = max(2, size * 0.18)
        let stack = model.vertical ? AnyLayout(VStackLayout(spacing: spacing)) : AnyLayout(HStackLayout(spacing: spacing))
        stack {
            ForEach(model.snapshot.pinned) { tile($0) }
            ForEach(model.snapshot.running) { tile($0) }
            SeparatorLine(vertical: model.vertical, length: size * 1.1)
            ForEach(model.snapshot.minimized) { tile($0) }
            tile(.trash)
        }
        .padding(inset)
        .background {
            ZStack {
                DockBackground(cornerRadius: cornerRadius)
                DragArea(showsGrip: false, vertical: model.vertical, canDrag: !model.locked, menu: settingsMenu)
            }
        }
        .overlay(alignment: model.vertical ? .top : .leading) { grip }
        .overlay { cornerHandles }
        .onDrop(of: [.fileURL, .plainText], isTargeted: nil) { model.handleDrop($0, on: nil) }
        // Magnification starts when the pointer enters the bar...
        .onContinuousHover(coordinateSpace: .named(Self.space)) { phase in
            if case .active(let point) = phase { hover.location = point }
        }
        .padding(model.vertical ? .trailing : .top, outerRoom)
        // ...and keeps going over the enlarged icons, until the pointer leaves them.
        .onContinuousHover(coordinateSpace: .named(Self.space)) { phase in
            switch phase {
            case .active(let point): if hover.location != nil { hover.location = point }
            case .ended: hover.location = nil
            }
        }
        .coordinateSpace(name: Self.space)
        .fixedSize()
    }

    private func tile(_ item: DockItem) -> some View {
        ItemTile(item: item, model: model, hover: hover)
    }

    /// Move hint, shown only while the pointer is over the dock (Apple's Dock shows none at rest).
    /// The whole background is the move handle.
    private var grip: some View {
        Capsule()
            .fill(.white.opacity(0.5))
            .frame(width: model.vertical ? min(18, size * 0.8) : 3, height: model.vertical ? 3 : min(18, size * 0.8))
            .padding(max(1.5, inset * 0.3))
            .opacity(hover.location != nil && !model.locked ? 1 : 0)
            .allowsHitTesting(false)
    }

    /// Four invisible corner handles, each as big as the corner padding.
    private var cornerHandles: some View {
        let side = max(8, inset + 2)
        return ZStack {
            ResizeHandle(corner: .topLeft, model: model).frame(width: side, height: side)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            ResizeHandle(corner: .topRight, model: model).frame(width: side, height: side)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
            ResizeHandle(corner: .bottomLeft, model: model).frame(width: side, height: side)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
            ResizeHandle(corner: .bottomRight, model: model).frame(width: side, height: side)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
        }
        .allowsHitTesting(!model.locked)
    }
}

/// The thin line between apps and minimized windows / Trash.
struct SeparatorLine: View {
    let vertical: Bool
    let length: Double

    var body: some View {
        Rectangle()
            .fill(.white.opacity(0.3))
            .frame(width: vertical ? length : 1, height: vertical ? 1 : length)
            .padding(vertical ? .vertical : .horizontal, max(2, length * 0.12))
    }
}
