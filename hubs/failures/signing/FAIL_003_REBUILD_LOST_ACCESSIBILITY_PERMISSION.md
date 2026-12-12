# FAIL_003: Every rebuild lost the Accessibility permission

Status: fixed

## Seen
After a rebuild, badges and minimized windows disappeared, though LazyDock was still listed as
allowed in Privacy & Security > Accessibility.

## Cause
Ad-hoc signing gives each build a new code hash. macOS ties the permission to the code
signature, so each build was a new, unknown app.

## Fix
`build_app.sh` signs with a stable identity (`LAZYDOCK_SIGN_IDENTITY`, else the first local
code-signing identity). The permission now survives rebuilds. After the switch, the permission
had to be removed and granted once more.

## Guard
Never ship an ad-hoc build to the machine that holds the permission.
