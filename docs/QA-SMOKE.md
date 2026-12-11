# iPhone smoke matrix (#92)

Simulator CI builds and runs the unit and integration tests on every push. This list covers what only a real iPhone
can show: rendering, the camera, the share sheet, interruptions and assistive settings. Use made-up meals, never a
real diary.

Record each run in the table at the bottom: device, iOS version, build (commit), and pass or what went wrong.

## Journeys

| # | Journey | Steps | Pass when |
|---|---------|-------|-----------|
| 1 | My foods, create to edit (#78) | Me → My foods → add "Test bar". Search "test bar", open portions, add, save. Undo from the banner. Add again, then open the meal in Diary and edit it. | No crash anywhere; the food's shape shows in search, portions, basket and Diary. |
| 2 | Backup share (#81) | Me → Export everything. Cancel the share sheet. Export again and save to Files. | Cancel says no backup was made and the backup card stays; saving updates it. |
| 3 | Restore, old and current files (#79, #80) | Restore a current export onto a phone with data, then the same file again. Restore a version 1 file. Try a damaged JSON file and an empty export with Replace on. | Second restore adds nothing. Version 1 opens and mentions the time zone. Damaged files show an error; an empty backup can't replace. The diary is untouched by refusals. |
| 4 | Photo tagging and Undo (#82, #83) | Snap a meal, tag two foods, save. Snap a different photo for the same meal, save, then Undo from the banner. | The first photo comes back with its two pins. |
| 5 | Capture after interruption | Start adding a meal with a photo; lock the phone or take a call; come back and save. Force-quit and reopen. | The meal is there once, with its photo. |
| 6 | Didn't eat (#84) | Add a photo-only lunch. Open the meal menu on Today and the add sheet's menu. | "Didn't eat" isn't offered for lunch; it is for an empty slot, and Undo removes it. |
| 7 | Celebration banner (#89) | Save a meal, then immediately switch tabs and save another. Undo the first banner if visible. | The app stays usable; Undo only affects its own save. |
| 8 | Ask Pip (#76, #87, #88) | Long-press Pip on Today; tap "Ask Pip about today"; with VoiceOver, use the Ask Pip action. Ask on an empty day, a photo-only day and a day with foods. | Answers say what was recorded; protein shows ounce-equivalents; no Ask action on decorative Pips. |
| 9 | Insights gaps (#85) | Leave a day empty between two logged days; add a photo-only day. | The trend shows gaps, not zeros; VoiceOver reads the summary. |

## Settings to repeat with

- VoiceOver on (journeys 1, 4, 7, 8).
- Largest Dynamic Type, including accessibility sizes (all journeys).
- Reduce Motion on (7, 8).
- Haptics off in Me (7).
- Dark appearance (1, 7, 9).

## Runs

| Date | Device | iOS | Commit | Result |
|------|--------|-----|--------|--------|
| | | | | |

## Simulator screenshots (CI)

Every CI run also runs `NouriUITests`: it adds a meal (search "rice", amount, save, banner, Undo), asks Pip,
and visits each tab in light, dark and very large text. A screenshot of each step is in the run's `screenshots`
artifact. The app runs those tests with `-uiTesting`, which keeps meals in memory and settings in a throwaway
suite (`Nouri/App/UITestMode.swift`), so they never touch a real diary. They complement this checklist; they
don't replace a run on a real iPhone.
