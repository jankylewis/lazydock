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

print(failures == 0 ? "ALL CHECKS PASSED" : "\(failures) CHECK(S) FAILED")
exit(failures == 0 ? 0 : 1)
