# BUG_001: The dock looked solid black

Found: 2026-12-10, user screenshot   Fixed: 6ced067   Status: fixed

## Seen
The glass background showed as an opaque black bar instead of see-through glass.

## Cause
`NSVisualEffectView` follows the window's active state by default. The dock panel never becomes
the active window (it is non-activating), so the material stayed in its inactive, opaque look.

## Fix
`src/App/View/DockBackground.swift`: `NSGlassEffectView` on macOS 26+; otherwise
`NSVisualEffectView` with `state = .active`, so it never depends on window focus.

## Family
Any view whose look depends on the window being key or main: materials, focus rings, control
tint. The panel never becomes key, so none of them may follow window state. Checked: only the
background used a material.

## Guard
Rule in LESSON_03: in a non-activating panel, pin every focus-dependent look to one state.
