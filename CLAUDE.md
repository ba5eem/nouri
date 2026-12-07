# Working on Nouri

- **Read `docs/REQUIREMENTS.md` before every change.** It lists the 36 capabilities carried over from Portion Size. No change may drop one. Update its "In Nouri" column whenever a feature moves.
- `docs/DESIGN.md` is the visual identity. The approved mockups are in `docs/mockups/png`. Today's empty state follows `S1-Today-New.png`.
- Native SwiftUI, iOS 17+, SwiftData, fully offline. Add no third-party dependencies.
- The app is built and tested in Xcode by the owner. Keep code conservative:
  - Swift 5 mode.
  - No `#Predicate`.
  - Filter queries in memory.
- Don't commit or push without the owner's approval.

## Feedback workflow

When the owner lists feedback or requests:

1. Open one GitHub issue per item on `ba5eem/nouri`, with labels (`bug`, `enhancement`, `settings`, `pip`, `today`, …).
2. Resolve it, commit with `Fixes #N`, push, comment on the issue with what changed, and close it.
