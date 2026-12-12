# BUG_009: Hiding Apple's Dock twice lost the user's own setting

Found: 2026-12-12, defaults readback   Fixed: 8b85e0a   Status: fixed

## Seen
The saved "previous auto-hide" value was `true`, though the user's own setting was off.

## Cause
`hide()` saved Apple's current value every time. A second hide saved LazyDock's own value
(auto-hide on) over the user's real one, so Show would have left auto-hide on.

## Fix
`src/App/System/SystemDock.swift`: Apple's values (auto-hide and its delay, or "not set") are
saved once, before the first change, and only while LazyDock has not changed them yet.

## Family
Every setting LazyDock writes into another app's domain: only `com.apple.dock` auto-hide and
auto-hide-delay. Both follow the save-once rule.

## Guard
Rule in LESSON_04.
