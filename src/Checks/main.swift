import CoreGraphics
import Foundation
import LazyDockCore

// Plain checks for the pure logic. Run: swift run LazyDockChecks (exit 1 on any failure).

nonisolated(unsafe) var failures = 0

func check(_ ok: Bool, _ name: String, line: Int = #line) {
    if ok { print("ok   \(name)") } else { failures += 1; print("FAIL \(name) (line \(line))") }
}

let screen = CGRect(x: 0, y: 0, width: 1000, height: 800)
let leftScreen = CGRect(x: -1920, y: 0, width: 1920, height: 1080)

// MARK: DockGeometry
for frame in [CGRect(x: 100, y: 100, width: 60, height: 300), CGRect(x: 0, y: 0, width: 60, height: 300)] {
    check(DockGeometry.clampedOrigin(of: frame, in: screen) == frame.origin, "inside stays \(frame.origin)")
}
let clampCases: [(CGRect, CGPoint)] = [
    (CGRect(x: -30, y: 100, width: 60, height: 300), CGPoint(x: 0, y: 100)),
    (CGRect(x: 980, y: 100, width: 60, height: 300), CGPoint(x: 940, y: 100)),
    (CGRect(x: 100, y: 700, width: 60, height: 300), CGPoint(x: 100, y: 500)),
    (CGRect(x: 100, y: -50, width: 60, height: 300), CGPoint(x: 100, y: 0)),
]
for (frame, expected) in clampCases {
    check(DockGeometry.clampedOrigin(of: frame, in: screen) == expected, "off-edge pulled in \(frame.origin)")
}
check(DockGeometry.clampedOrigin(of: CGRect(x: 10, y: 10, width: 60, height: 900), in: screen) == CGPoint(x: 10, y: -100),
      "taller than screen pinned to top")
check(DockGeometry.clampedOrigin(of: CGRect(x: -10, y: 100, width: 60, height: 300), in: leftScreen) == CGPoint(x: -60, y: 100),
      "second screen left of main (negative x)")

let near = CGRect(x: 12, y: 300, width: 60, height: 300)
check(DockGeometry.snappedOrigin(of: near, in: screen) == CGPoint(x: 4, y: 300), "drop near left edge snaps")
let far = CGRect(x: 200, y: 300, width: 60, height: 300)
check(DockGeometry.snappedOrigin(of: far, in: screen) == far.origin, "drop far from edges stays")
check(DockGeometry.settledOrigin(of: CGRect(x: -15, y: 300, width: 60, height: 300), in: screen) == CGPoint(x: 4, y: 300),
      "drop half off-screen settles on the edge")

let anchored = DockGeometry.topLeftAnchored(CGRect(x: 50, y: 400, width: 60, height: 200), newSize: CGSize(width: 300, height: 60))
check(anchored.minX == 50 && anchored.maxY == 600 && anchored.size == CGSize(width: 300, height: 60),
      "vertical -> horizontal keeps the top-left corner")

for display in [screen, leftScreen] {
    let frame = CGRect(x: display.minX + 100, y: 200, width: 60, height: 300)
    let offset = DockGeometry.topLeftOffset(of: frame, on: display)
    check(DockGeometry.frame(topLeftOffset: offset, size: frame.size, on: display) == frame, "offset round-trip on \(display.minX)")
}

let base = CGRect(x: 100, y: 100, width: 60, height: 300)
let small = CGSize(width: 30, height: 150)
check(DockGeometry.anchored(base, newSize: small, keeping: .topLeft) == CGRect(x: 100, y: 250, width: 30, height: 150),
      "shrink keeping top-left")
check(DockGeometry.anchored(base, newSize: small, keeping: .bottomRight) == CGRect(x: 130, y: 100, width: 30, height: 150),
      "shrink keeping bottom-right")
check(DockGeometry.anchored(base, newSize: small, keeping: .topRight) == CGRect(x: 130, y: 250, width: 30, height: 150),
      "shrink keeping top-right")
check(DockCorner.bottomRight.opposite == .topLeft && DockCorner.topRight.opposite == .bottomLeft, "opposite corners")
let start = CGSize(width: 60, height: 300)
check(DockGeometry.resizeRatio(start: start, drag: CGVector(dx: 30, dy: 0), from: .bottomRight) == 1.5,
      "bottom-right dragged right grows")
check(DockGeometry.resizeRatio(start: start, drag: CGVector(dx: 0, dy: 150), from: .bottomRight) == 0.5,
      "bottom-right dragged up (inward) shrinks")
check(DockGeometry.resizeRatio(start: start, drag: CGVector(dx: -30, dy: 0), from: .topLeft) == 1.5,
      "top-left dragged left grows")
check(DockGeometry.resizeRatio(start: start, drag: CGVector(dx: 6, dy: 150), from: .topRight) == 1.5,
      "the axis that moved more wins")
check(DockGeometry.resizeRatio(start: start, drag: CGVector(dx: -500, dy: 0), from: .bottomRight) == 0.05,
      "ratio never reaches zero")
check(DockGeometry.clampedIconSize(4) == 16 && DockGeometry.clampedIconSize(500) == 128
      && DockGeometry.clampedIconSize(40) == 40, "icon size kept in 16...128")

func near(_ a: Double, _ b: Double) -> Bool { abs(a - b) < 0.001 }
check(near(DockGeometry.magnification(distance: 0, tileSize: 20, maxScale: 3), 3), "full size under the pointer")
check(DockGeometry.magnification(distance: 60, tileSize: 20, maxScale: 3) == 1, "normal size past the reach")
let mid = DockGeometry.magnification(distance: 30, tileSize: 20, maxScale: 3)
check(mid > 1 && mid < 3, "eases between")
check(DockGeometry.magnification(distance: 0, tileSize: 20, maxScale: 1) == 1, "no magnification when off")
check(DockGeometry.magnifiedShift(center: 100, pointer: 100, tileSize: 20, maxScale: 3) == 0, "tile under pointer stays")
check(DockGeometry.magnifiedShift(center: 120, pointer: 100, tileSize: 20, maxScale: 3) > 0
      && DockGeometry.magnifiedShift(center: 80, pointer: 100, tileSize: 20, maxScale: 3) < 0, "neighbours pushed away")
check(near(DockGeometry.magnifiedShift(center: 500, pointer: 100, tileSize: 20, maxScale: 3),
           DockGeometry.magnifiedShift(center: 900, pointer: 100, tileSize: 20, maxScale: 3)), "far tiles shift equally")

let resting = DockGeometry.barStretch(first: 15, last: 285, length: 300, pointer: 150,
                                     tileSize: 20, maxScale: 1, inset: 5)
check(resting.start == 0 && resting.end == 0, "no magnification: bar keeps its length")
let stretched = DockGeometry.barStretch(first: 15, last: 285, length: 300, pointer: 20,
                                        tileSize: 20, maxScale: 3, inset: 5)
check(stretched.start > 0, "pointer near the start: bar grows at the start")
check(stretched.end > 0, "far end grows too (every icon past the pointer is pushed out)")

// MARK: PinnedList
check(PinnedList(paths: ["a", "b", "a", "c"]).paths == ["a", "b", "c"], "duplicates dropped, order kept")

var list = PinnedList(paths: ["a"])
list.pin("b"); list.pin("b")
check(list.paths == ["a", "b"], "pin adds once")
list.unpin("a")
check(list.paths == ["b"], "unpin removes")

for (offset, expected) in [(-1, ["a", "c", "b"]), (1, ["a", "b", "c"]), (-5, ["c", "a", "b"])] {
    var moving = PinnedList(paths: ["a", "b", "c"])
    moving.move("c", by: offset)
    check(moving.paths == expected, "move by \(offset) stops at ends")
}

var placing = PinnedList(paths: ["a", "b", "c"])
placing.place("c", before: "a")
check(placing.paths == ["c", "a", "b"], "drag c before a")
placing.place("new", before: "b")
check(placing.paths == ["c", "a", "new", "b"], "drag an unpinned app in pins it")
placing.place("x", before: "missing")
check(placing.paths == ["c", "a", "new", "b"], "drop on an unpinned target changes nothing")

var spacing = PinnedList(paths: ["a", "b"])
spacing.insert("spacer:1", after: "a")
spacing.insert("spacer:2", after: nil)
check(spacing.paths == ["a", "spacer:1", "b", "spacer:2"], "spacer after an item and at the end")

var dropping = PinnedList(paths: ["a", "b", "c"])
dropping.drop("a", before: "c")
check(dropping.paths == ["b", "a", "c"], "drag a before c")
dropping.drop("b", before: nil)
check(dropping.paths == ["a", "c", "b"], "let go past the last pinned tile: moves to the end")
dropping.drop("run", before: "running-app")
check(dropping.paths == ["a", "c", "b", "run"], "running app dropped among running apps: pinned at the end")
dropping.drop("c", before: "c")
check(dropping.paths == ["a", "c", "b", "run"], "dropped on itself: no change")

check(!DockGeometry.isDraggedOff(along: 50, across: 10, length: 300, thickness: 30, margin: 20), "inside the bar: kept")
check(!DockGeometry.isDraggedOff(along: 50, across: 45, length: 300, thickness: 30, margin: 20), "just past the edge: kept")
check(DockGeometry.isDraggedOff(along: 50, across: 80, length: 300, thickness: 30, margin: 20), "well away from the bar: removed")
check(DockGeometry.isDraggedOff(along: -40, across: 10, length: 300, thickness: 30, margin: 20), "past the start: removed")

print(failures == 0 ? "ALL CHECKS PASSED" : "\(failures) CHECK(S) FAILED")
exit(failures == 0 ? 0 : 1)
