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
