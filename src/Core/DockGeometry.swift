import CoreGraphics

/// Pure geometry for placing the dock panel. All rects use macOS screen
/// coordinates (origin bottom-left, y grows upward).
public enum DockGeometry {
    /// Gap kept between the dock and a screen edge when snapped or clamped.
    public static let edgeMargin: CGFloat = 4
    /// Distance from an edge at which a drop snaps onto that edge.
    public static let snapThreshold: CGFloat = 20
    /// Default spot on a screen with no saved position: offset from its top-left corner.
    public static let defaultTopLeftOffset = CGPoint(x: 100, y: 60)

    /// Origin that keeps `frame` fully inside `visible`. If the frame is larger
    /// than `visible` it is pinned to the top-left corner.
    public static func clampedOrigin(of frame: CGRect, in visible: CGRect) -> CGPoint {
        let minX = visible.minX
        let maxX = max(minX, visible.maxX - frame.width)
        let maxY = visible.maxY - frame.height
        let minY = min(visible.minY, maxY)
        return CGPoint(
            x: min(max(frame.minX, minX), maxX),
            y: min(max(frame.minY, minY), maxY)
        )
    }

    /// Origin after snapping onto any edge closer than `snapThreshold`.
    public static func snappedOrigin(of frame: CGRect, in visible: CGRect) -> CGPoint {
        var origin = frame.origin
        if abs(frame.minX - visible.minX) < snapThreshold {
            origin.x = visible.minX + edgeMargin
        } else if abs(visible.maxX - frame.maxX) < snapThreshold {
            origin.x = visible.maxX - frame.width - edgeMargin
        }
        if abs(frame.minY - visible.minY) < snapThreshold {
            origin.y = visible.minY + edgeMargin
        } else if abs(visible.maxY - frame.maxY) < snapThreshold {
            origin.y = visible.maxY - frame.height - edgeMargin
        }
        return origin
    }

    /// Final origin for a dropped dock: snap, then keep it on screen.
    public static func settledOrigin(of frame: CGRect, in visible: CGRect) -> CGPoint {
        let snapped = CGRect(origin: snappedOrigin(of: frame, in: visible), size: frame.size)
        return clampedOrigin(of: snapped, in: visible)
    }

    /// Resize keeping the top-left corner fixed, so the dock grows down/right.
    public static func topLeftAnchored(_ frame: CGRect, newSize: CGSize) -> CGRect {
        CGRect(x: frame.minX, y: frame.maxY - newSize.height, width: newSize.width, height: newSize.height)
    }

    /// Offset of `frame`'s top-left corner from `screen`'s top-left corner
    /// (x to the right, y downward), so a saved spot survives resolution changes.
    public static func topLeftOffset(of frame: CGRect, on screen: CGRect) -> CGPoint {
        CGPoint(x: frame.minX - screen.minX, y: screen.maxY - frame.maxY)
    }

    /// Inverse of `topLeftOffset`.
    public static func frame(topLeftOffset offset: CGPoint, size: CGSize, on screen: CGRect) -> CGRect {
        CGRect(x: screen.minX + offset.x, y: screen.maxY - offset.y - size.height,
               width: size.width, height: size.height)
    }
}

/// A corner of the dock, used for corner resizing.
public enum DockCorner: Sendable {
    case topLeft, topRight, bottomLeft, bottomRight

    public var opposite: DockCorner {
        switch self {
        case .topLeft: .bottomRight
        case .topRight: .bottomLeft
        case .bottomLeft: .topRight
        case .bottomRight: .topLeft
        }
    }

    var isRight: Bool { self == .topRight || self == .bottomRight }
    var isTop: Bool { self == .topLeft || self == .topRight }
}

extension DockGeometry {
    public static let minIconSize: Double = 16
    public static let maxIconSize: Double = 128

    /// New frame of `newSize` that keeps `corner` of `frame` where it is.
    public static func anchored(_ frame: CGRect, newSize: CGSize, keeping corner: DockCorner) -> CGRect {
        let x = corner.isRight ? frame.maxX - newSize.width : frame.minX
        let y = corner.isTop ? frame.maxY - newSize.height : frame.minY
        return CGRect(x: x, y: y, width: newSize.width, height: newSize.height)
    }

    /// Scale factor for a corner drag: dragging the corner outward grows the dock,
    /// inward shrinks it. Follows whichever axis moved more, relative to the dock's size.
    /// `drag` is in screen points (y up).
    public static func resizeRatio(start: CGSize, drag: CGVector, from corner: DockCorner) -> Double {
        guard start.width > 0, start.height > 0 else { return 1 }
        let outwardX = corner.isRight ? drag.dx : -drag.dx
        let outwardY = corner.isTop ? drag.dy : -drag.dy
        let widthRatio = (start.width + outwardX) / start.width
        let heightRatio = (start.height + outwardY) / start.height
        let ratio = abs(widthRatio - 1) >= abs(heightRatio - 1) ? widthRatio : heightRatio
        return max(ratio, 0.05)
    }

    /// Icon size kept inside the allowed range.
    public static func clampedIconSize(_ size: Double) -> Double {
        min(max(size, minIconSize), maxIconSize)
    }
}

extension DockGeometry {
    /// How many tiles on each side of the pointer magnification reaches.
    public static let magnifyReach: Double = 3

    /// Apple-style magnification: `maxScale` under the pointer, easing back to 1
    /// over `magnifyReach` tiles on each side (cosine falloff).
    public static func magnification(distance: Double, tileSize: Double, maxScale: Double) -> Double {
        guard maxScale > 1, tileSize > 0 else { return 1 }
        let span = tileSize * magnifyReach
        guard distance < span else { return 1 }
        return 1 + (maxScale - 1) * cos(distance / span * Double.pi / 2)
    }

    /// How far a tile centred at `center` is pushed along the dock, away from the pointer,
    /// so magnified tiles sit side by side instead of overlapping. It is the integral of the
    /// extra size between the pointer and the tile, so neighbours move smoothly.
    public static func magnifiedShift(center: Double, pointer: Double, tileSize: Double, maxScale: Double) -> Double {
        guard maxScale > 1, tileSize > 0 else { return 0 }
        let span = tileSize * magnifyReach
        let distance = min(abs(center - pointer), span)
        let shift = (maxScale - 1) * span * (2 / Double.pi) * sin(distance / span * Double.pi / 2)
        return center >= pointer ? shift : -shift
    }
}

extension DockGeometry {
    /// How far the bar must stretch at its start and end so it still holds every icon while
    /// magnifying, as Apple's Dock does. `first`/`last` are the end tiles' centres and
    /// `length` the bar's resting length, all along the dock axis in bar coordinates.
    public static func barStretch(first: Double, last: Double, length: Double, pointer: Double,
                                  tileSize: Double, maxScale: Double, inset: Double) -> (start: Double, end: Double) {
        func edge(_ center: Double, _ side: Double) -> Double {
            let scale = magnification(distance: abs(center - pointer), tileSize: tileSize, maxScale: maxScale)
            let shift = magnifiedShift(center: center, pointer: pointer, tileSize: tileSize, maxScale: maxScale)
            return center + shift + side * scale * tileSize / 2
        }
        let start = max(0, inset - edge(first, -1))
        let end = max(0, edge(last, 1) + inset - length)
        return (start, end)
    }

    /// A tile let go this far outside the bar is removed, as on Apple's Dock.
    /// `along` / `across` are the pointer in bar coordinates; `margin` is how far out counts.
    public static func isDraggedOff(along: Double, across: Double, length: Double,
                                    thickness: Double, margin: Double) -> Bool {
        along < -margin || along > length + margin || across < -margin || across > thickness + margin
    }
}
