# FAIL_001: Swift Testing macros missing with Command Line Tools only

Status: worked around

## Seen
`import Testing` with `@Test` failed to build: the macro plugin could not be found.

## Cause
Only the Command Line Tools are installed (no Xcode). They ship the Swift compiler but not the
macro plugins that Swift Testing needs.

## Fix
`src/Checks` is a plain executable check runner (`check(condition, name)`, exit 1 on failure),
run by `swift run LazyDockChecks` and first in `build_app.sh`.

## Guard
Keep testable logic in `src/Core` (no AppKit), so the runner covers it without UI.
