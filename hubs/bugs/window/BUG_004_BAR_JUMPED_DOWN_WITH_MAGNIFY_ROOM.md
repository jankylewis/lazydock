# BUG_004: The bar jumped down when magnification room was added

Found: 2026-12-11, window readback   Fixed: 804da98   Status: fixed

## Seen
After transparent room was added around the bar for magnified icons, the visible bar moved
down on screen by the size of that room (window bounds readback: window Y moved, bar with it).

## Cause
Placement saved and restored the **window** frame. Adding room grew the window around the bar,
so the same saved window origin put the bar somewhere else.

## Fix
`src/App/Panel/PanelController.swift`: placement works on the visible bar. `placeBar` clamps and
snaps the bar inside the display, then wraps the window around it with `barInsets`.
Saved offsets are bar offsets per display.

## Family
Anything stored or compared as a window frame while the window has see-through padding:
snapping, clamping to the display, the drag-end settle, resize anchoring. All now use the bar.

## Guard
Rule in LESSON_02: place and save what the user sees (the bar), never the padded window.
