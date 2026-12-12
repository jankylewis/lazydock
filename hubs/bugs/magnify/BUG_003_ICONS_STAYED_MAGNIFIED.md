# BUG_003: Icons stayed magnified after the pointer left

Found: 2026-12-11, pointer readback   Fixed: 804da98   Status: fixed

## Seen
The pointer was read at a point far from the dock while the dock still showed the magnified wave.

## Cause
SwiftUI hover did not always get the exit event from the non-activating panel, so the last
pointer position stayed set.

## Fix
`PanelController` tracks the pointer itself: a tracking area on the hosting view plus a global
mouse-moved monitor. Leaving the bar clears the pointer with a short ease-out.

## Family
Every hover-driven look: magnification, bar stretch, the move grip. All read the same `DockHover`.

## Guard
One source of pointer truth (`DockHover`), fed only by `PanelController`.
