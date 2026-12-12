# BUG_005: Clicking a magnified app did not open it

Found: 2026-12-11, user report   Fixed: 7db3501   Status: fixed

## Seen
Clicking the big, magnified icon did nothing, or started moving the whole dock.

## Cause
Click, menu, drag and drop were attached to the tile's resting frame. A magnified icon is drawn
much larger than that frame, so most clicks landed on the dock background (the move handle).

## Fix
`src/App/View/ItemTile.swift`: the interactions are attached to the icon image **before**
`scaleEffect`, so the hit area grows and moves with the icon you see.

## Family
Every hit area under a transform: badges, the minimized-window glyph, spacers. All sit inside
the same scaled view now.

## Guard
Rule in LESSON_03: attach interactions to the drawn thing, inside its transform.
