# LESSON_02: Place and save what the user sees, not the padded window

The dock window is bigger than the bar: it has see-through room for magnified icons, and that
room changes with icon size and magnification. A saved window frame puts the bar somewhere new
whenever the room changes.

**Rule:** snapping, clamping, saving and restoring use the visible bar's frame. The window is
derived from the bar plus `barInsets`, never the other way round.
