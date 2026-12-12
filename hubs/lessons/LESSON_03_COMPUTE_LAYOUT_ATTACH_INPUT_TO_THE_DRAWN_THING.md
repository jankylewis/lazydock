# LESSON_03: Compute layout from numbers; attach input to the drawn thing

In a borderless, non-activating panel, several SwiftUI and AppKit helpers did not behave as in a
normal window: geometry callbacks did not fire (BUG_002), hover exit was lost (BUG_003), the
material followed window focus (BUG_001), and a live icon was fetched differently per size
(BUG_011).

**Rules:**
- Compute positions from the layout numbers; do not read them back from callbacks.
- Track the pointer in one place (`PanelController` to `DockHover`).
- Pin every focus-dependent look to one state.
- Attach clicks, menus and gestures inside the same transform as the drawn view (BUG_005).
- Render system images once into a fixed picture before drawing them at changing sizes.
