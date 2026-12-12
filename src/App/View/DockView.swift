import LazyDockCore
import SwiftUI

/// The dock bar, in Apple's order: pinned | running | separator | minimized windows | Trash.
/// Vertical or horizontal; the whole bar resizes to its content.
struct DockView: View {
    @ObservedObject var model: DockModel
    @ObservedObject var hover: DockHover
    let settingsMenu: () -> NSMenu

    /// Coordinates of the visible bar (top-left origin), shared with PanelController's pointer.
    static let barSpace = "LazyDockBar"

    private var size: Double { model.iconSize }
    private var cornerRadius: Double { max(10, size * 0.6) }
    private var inset: Double { max(5, size * 0.35) }
    private var spacing: Double { max(2, size * 0.18) }
    private var separatorLength: Double { size * 1.1 }

    /// Centre of every tile along the dock, from the same numbers the stack lays out with,
    /// so the magnification wave knows where each icon is without measuring.
    private var centers: [String: Double] {
        var position = inset
        var result: [String: Double] = [:]
        func add(_ item: DockItem) {
            let length = item.kind == .spacer && item.isSmallSpacer ? size / 2 : size
            result[item.id] = position + length / 2
            position += length + spacing
        }
        model.snapshot.pinned.forEach(add)
        model.snapshot.running.forEach(add)
        position += SeparatorLine.thickness(length: separatorLength) + spacing
        model.snapshot.minimized.forEach(add)
        add(.trash)
        return result
    }

    /// Resting length of the bar along the dock axis.
    private func restingLength(_ centers: [String: Double]) -> Double {
        (centers[DockItem.trash.id] ?? 0) + size / 2 + inset
    }

    /// How much the bar stretches at each end while magnifying, so it holds every icon.
    private func stretch(_ centers: [String: Double]) -> (start: Double, end: Double) {
        let snapshot = model.snapshot
        guard let point = hover.location,
              let firstID = (snapshot.pinned.first ?? snapshot.running.first)?.id,
              let first = centers[firstID], let last = centers[DockItem.trash.id]
        else { return (0, 0) }
        return DockGeometry.barStretch(first: first, last: last, length: restingLength(centers),
                                       pointer: model.vertical ? point.y : point.x,
                                       tileSize: size, maxScale: model.maxScale, inset: inset)
    }

    var body: some View {
        let centers = centers
        let stretch = stretch(centers)
        let axisRoom = model.axisRoom
        let stack = model.vertical ? AnyLayout(VStackLayout(spacing: spacing)) : AnyLayout(HStackLayout(spacing: spacing))
        stack {
            ForEach(model.snapshot.pinned) { tile($0, centers) }
            ForEach(model.snapshot.running) { tile($0, centers) }
            SeparatorLine(vertical: model.vertical, length: separatorLength)
            ForEach(model.snapshot.minimized) { tile($0, centers) }
            tile(.trash, centers)
        }
        .padding(inset)
        .coordinateSpace(name: Self.barSpace)
        .background {
            ZStack {
                DockBackground(cornerRadius: cornerRadius)
                DragArea(showsGrip: false, vertical: model.vertical, canDrag: !model.locked, menu: settingsMenu)
            }
            // Stretch past both ends while magnifying (drawn into the see-through room).
            .padding(model.vertical ? .top : .leading, -stretch.start)
            .padding(model.vertical ? .bottom : .trailing, -stretch.end)
        }
        .overlay(alignment: model.vertical ? .top : .leading) { grip.offset(x: model.vertical ? 0 : -stretch.start,
                                                                             y: model.vertical ? -stretch.start : 0) }
        .overlay { cornerHandles }
        .onDrop(of: [.fileURL], isTargeted: nil) { model.handleDrop($0, on: nil) }
        // See-through room for magnified icons; the pointer is tracked by PanelController.
        .padding(model.vertical ? .trailing : .top, model.outerRoom)
        .padding(model.vertical ? .vertical : .horizontal, axisRoom)
        .fixedSize()
    }

    private func tile(_ item: DockItem, _ centers: [String: Double]) -> some View {
        ItemTile(item: item, center: centers[item.id] ?? 0, model: model, hover: hover) { dragged, point in
            endDrag(dragged, at: point, centers)
        }
    }

    /// A dragged tile let go: far from the bar removes it, otherwise it moves before the
    /// first tile whose centre is past the pointer (or to the end of the pinned part).
    private func endDrag(_ item: DockItem, at point: CGPoint, _ centers: [String: Double]) {
        let along = model.vertical ? point.y : point.x
        let across = model.vertical ? point.x : point.y
        if DockGeometry.isDraggedOff(along: along, across: across, length: restingLength(centers),
                                     thickness: size + 2 * inset, margin: size) {
            hover.location = nil
            model.dragOff(item)
            return
        }
        let order = (model.snapshot.pinned + model.snapshot.running).filter { $0.id != item.id }
        model.dropTile(item, before: order.first { (centers[$0.id] ?? 0) > along })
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

    /// Size of the separator along the dock (line + padding on both sides).
    static func thickness(length: Double) -> Double { 1 + 2 * padding(length: length) }
    private static func padding(length: Double) -> Double { max(2, length * 0.12) }

    var body: some View {
        Rectangle()
            .fill(.white.opacity(0.3))
            .frame(width: vertical ? length : 1, height: vertical ? 1 : length)
            .padding(vertical ? .vertical : .horizontal, Self.padding(length: length))
    }
}
