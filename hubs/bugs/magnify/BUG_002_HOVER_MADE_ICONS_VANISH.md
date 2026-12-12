# BUG_002: Hovering made the icons vanish

Found: 2026-12-11, user screenshot   Fixed: 804da98   Status: fixed

## Seen
As soon as the pointer touched the dock, icons disappeared out of the bar.

## Cause
Tile centres came from `onGeometryChange`, which never fired in this setup, so every centre was 0.
The magnification shift then pushed every icon far out of the bar.

## Fix
`src/App/View/DockView.swift`: centres are computed from the same numbers the stack lays out with
(inset, spacing, tile length, separator thickness). No measuring.

## Family
Any value read back from layout callbacks: tile centres, bar length, stretch. All are now computed.

## Guard
`src/Checks`: magnification, shift and bar-stretch checks. Rule in LESSON_03.
