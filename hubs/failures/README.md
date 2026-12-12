# Failures

Build, signing, tool and git failures: things that broke the work, not the app.

| Id       | Family       | What failed                                                 | Status        |
|----------|--------------|-------------------------------------------------------------|---------------|
| FAIL_001 | `toolchain/` | Swift Testing macros missing with Command Line Tools only   | worked around |
| FAIL_002 | `toolchain/` | SwiftUI `@State` macro plugin missing                       | worked around |
| FAIL_003 | `signing/`   | Every rebuild lost the Accessibility permission             | fixed         |
| FAIL_004 | `git/`       | First push refused (403): wrong GitHub account active       | fixed         |
| FAIL_005 | `install/`   | Reinstalling a companion app wiped features never committed | fixed         |

Next id: FAIL_006.
