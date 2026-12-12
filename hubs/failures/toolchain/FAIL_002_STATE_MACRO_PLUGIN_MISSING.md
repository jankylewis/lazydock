# FAIL_002: SwiftUI @State macro plugin missing

Status: worked around

## Seen
A view using `@State` failed to build with a missing macro plugin error.

## Cause
Same as FAIL_001: the Command Line Tools SDK lacks this plugin.

## Fix
Per-view state lives in a small `ObservableObject` held with `@StateObject` (for example
`TileState` in `ItemTile.swift`).

## Guard
Do not use `@State` or other macros (`@Observable`, `#Preview`) until Xcode is installed.
