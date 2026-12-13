# Nouri — required capabilities

Nouri must do everything the Portion Size app did. This list comes from the original app. **Every change must keep every item below working.** If a change removes or weakens one, stop and ask first.

Check this file before starting any feature, and update the "In Nouri" column when an item moves. A design change can change *how* an item looks. It can never drop the item.

Status key:
- ✅ in the app
- 🟡 partial; the gap is described
- ➖ doesn't apply to a native app; the reason is given

## Logging meals

| # | Requirement | In Nouri | Status |
|---|---|---|---|
| 1 | Six meal slots each day: Breakfast, Morning Snack, Lunch, Afternoon Snack, Dinner, Evening Snack. | `Meal` enum. The six glyphs ring Today's plate and pick the meal there; a picked glyph shows its name for a moment (#135). The ⋯ menu on Today's Add button also lists the meals, and the log sheet has a switcher. | ✅ |
| 2 | Photo and tag: take or pick a photo, tap each food in it, search for that food, set the amount. | Camera button → `PhotoTagView`. Tap a spot to drop a numbered tag, search the food, choose the portion. You can tag one photo many times. Tag positions are saved on each food (`tagX/tagY`) and shown again when editing. | ✅ |
| 3 | Photo only: save a photo with a description and the number of items, without tagging foods. | "Save photo only" in `PhotoTagView` → description plus item count. Saved as `MealEntry.note` and `.itemCount`. Adding a photo only to a meal that already has foods or a note keeps them: a new description is added under the old one, and the meal's item count and logging method stay (#139). | ✅ |
| 4 | Record from memory: describe the meal in words and search to add foods, with no photo. | Log sheet: "Describe it" note field, plus search. Commas split a description into several searches. | ✅ |
| 5 | Recent meals: re-log a meal you logged before in one step. | Log sheet "Favorites and recent meals": one row of one-line chips; a recent meal is added again in one tap. Today also has "Usual for {meal}". | ✅ |
| 6 | Did not eat: mark a meal slot as skipped. | The ⋯ menu on Today's Add button, and the log sheet menu: "Didn't eat". Saved as `MealEntry.skipped`. Shown on the plate ring and in the Diary. | ✅ |
| 7 | Leftovers: photograph what's left, use a slider to say how much you ate. Totals are reduced to match; can be set per food. | Edit meal → Leftovers: a leftovers photo, a slider for the whole meal, and a slider per food (`eatenFraction`). Every total uses grams × eaten. | ✅ |

## Food search and amounts

| # | Requirement | In Nouri | Status |
|---|---|---|---|
| 8 | Built-in food list: 6,754 USDA foods with synonyms, categories, food types and nutrition per 100 g. | `Resources/Data/foods.json`, built by `tools/build_food_db.py` from food data set v3 (`data/food-data-v3.json`). It has every synonym, the simplified name, the category and food type. 6,752 foods: the 2 with no verified nutrition in v3 (dragon fruit, cooked tree fern) are left out rather than shown with wrong values. | ✅ |
| 9 | Fuzzy search: catches typos and synonyms, with tuned ranking (config/search-scores.json). | `SearchIndex` ports the original scoring: base scores, common-food category boosts and penalties, derivative, problem-phrase, meatless and beverage penalties. The weights are read from the bundled `search-scores.json`. Typos fall back to edit-distance matching. | ✅ |
| 10 | Amounts: by standard portion times how many, or by typing grams directly. | `PortionView`: portion chips and a quarter-step count (¼, ½, ¾ …), or a "Grams" field. | ✅ |
| 11 | Food grouping: beverages, meat proteins and meatless foods recognized by keyword. | `FoodKeywords`: the original `BEVERAGE_KEYWORDS`, `MEAT_PROTEIN_KEYWORDS` and `MEATLESS_KEYWORDS`. Gives `Food.kind`, which is used in ranking and labels. | ✅ |

## Editing and deleting

| # | Requirement | In Nouri | Status |
|---|---|---|---|
| 12 | Edit a logged meal: description, grams, portion or count, add foods, remove foods, replace the photo. | `EditMealSheet`. | ✅ |
| 13 | Delete a logged meal, with confirmation. | `EditMealSheet` → "Remove this meal" → confirmation dialog. | ✅ |
| 14 | View a meal's nutrition breakdown. | `EditMealSheet` → Nutrition: calories, the five groups, saturated fat, added sugar. | ✅ |

## Tracking

| # | Requirement | In Nouri | Status |
|---|---|---|---|
| 15 | Daily calories compared with your target. | Insights → Energy: calories against the estimated need. | ✅ |
| 16 | Food groups in cup/oz equivalents, each compared with target. | Insights → food-group rows ("1 of 2 cup-eq."), plus the balance plate. | ✅ |
| 17 | Limits: saturated fat and added sugar against a daily maximum, with warnings at the limit. | Saturated fat comes from USDA FNDDS ("Fatty acids, total saturated"); added sugar from USDA FPED. Insights → Limits, with a warning at 100% using the original message. Today shows a gentle note when a limit is reached. | ✅ |
| 18 | Food-group breakdown: tap a group to see contributing foods and % of goal each. | Insights → tap a group → `GroupDetailView`. | ✅ |
| 19 | Dates: move between days and weeks, or jump to any date. | Diary: week strip with arrows and swipe, day selection, month grid, and "Jump to date" (graphical date picker). Insights: day arrows. | ✅ |

## Personal targets

| # | Requirement | In Nouri | Status |
|---|---|---|---|
| 20 | Profile: sex, age, height, weight (metric or US) and activity. | Me → About you. Typed number fields (ft + in or cm; lb or kg) that accept only finite values in a sensible range. Age is 18 to 120: Nouri is for adults only, and a younger saved age falls back to general amounts. A shown 0 clears when tapped and other values are selected, so typing replaces them; the keyboard bar has Next and Done. Activity has four levels (mostly sitting, lightly active, active, very active), each explained with an example day. | ✅ |
| 21 | Life stage: pregnant (trimester), breastfeeding (first/second 6 months), neither. | Me → About you. Shown and counted only for a female profile aged 9–60; switching sex clears it. | ✅ |
| 22 | Diet plan: USDA MyPlate or Mediterranean. | Me → Plan: Dietary Guidelines (DGA 2025–2030, the default), Mediterranean and Vegetarian (DGA 2020–2025 Tables A3-5, A3-4), DASH (NHLBI servings by calorie level), and Paleo and Keto (labelled as Nouri's adaptations, keto with a see-a-professional note). An optional eating window (12:12, 14:10, 16:8, any start hour) for intermittent fasting shows on Today as a plain line and changes no amounts. | ✅ |
| 23 | Targets calculated from the profile (DRI EER, USDA tables). Calorie target shown, not editable. | `MyPlateCalculator` ports the original's branches and tables. Food-group amounts follow the DGA 2025–2030: vegetables 3, fruits 2, dairy 3 (at most 4) and whole grains 3 (kept within 2–4) servings at 2,000 kcal, scaled to the energy estimate; protein foods from 1.2 g protein per kg (at most the BMI-25 weight), less dairy protein, at 7 g per oz-eq; saturated fat under 10% of calories; added sugars capped at 30 g (10 g a meal). Adults 19+ use the National Academies' 2023 DRI energy equations, one per activity level; age 18 uses the IOM DRI (2005) EER equation, corrected so the activity coefficient multiplies only the weight and height terms, and boys use the boys' equation. Me explains where the number comes from. Golden values are unit-tested. The target is pinned at the top of Me (with the five daily amounts), updates live as the profile changes, and has no edit control. Also shown in Insights. | ✅ |
| 24 | Incomplete profile: default targets plus a banner asking to finish the profile. | `ProfileBanner` on Insights, and as a one-line "Finish your profile" pill on Today so the plate stays in view (#134). Tapping it opens Me. | ✅ |
| 25 | Weight goal (lose/gain) supported by the calculation. | Supported and settable in Me → Plan. | ✅ |

## History and exports

| # | Requirement | In Nouri | Status |
|---|---|---|---|
| 26 | Meal history: every logged day, newest first. | Diary → History. | ✅ |
| 27 | Trend chart: a line chart of history. Not in the PDF export. | Insights → Trend (Swift Charts). Left out of the PDF, as in the original. | ✅ |
| 28 | PDF export: the full meal history as a table. | Me → Your data → "Export PDF" (`PDFExport`). Rows taller than a page continue on the next page. There's also a complete, versioned JSON export (docs/DATA-EXPORT.md). Exported files are removed on erase. | ✅ |

## Reminders

| # | Requirement | In Nouri | Status |
|---|---|---|---|
| 29 | Meal reminders for all six slots: separate switches and times, with editable messages. | Me → Meal reminders. Each meal has a switch, a time and a message. The defaults are the original messages. Unlike the PWA, native notifications also fire when the app is closed. Like the original, they don't check whether you've already logged. A reminder shows as on only when notifications are allowed; if they're off, Reminders explains and links to Settings. | ✅ |

## Learning

| # | Requirement | In Nouri | Status |
|---|---|---|---|
| 30 | Tutorial videos: 13 videos (MyPlate groups, Mediterranean, low sodium, low-sugar fruits, labels, SMART goals). | Me → Learn (moved off the tab bar; Insights took its tab): the original 12 YouTube videos plus the tutorial = 13 items. The videos open in YouTube; they're the only part of the app that goes online, and only when tapped. | ✅ |
| 31 | Step-by-step tutorial on how to use the app. | `TutorialView`: three large-type slides, shown on first launch and from Learn. | ✅ |

## Settings and controls

| # | Requirement | In Nouri | Status |
|---|---|---|---|
| 32 | Settings password. | Me → Settings lock: set a password. The profile, plan, screens, data and usage log then stay locked until it's entered. The verifier is PBKDF2-SHA256 with a random salt, kept in the Keychain (this device only), with growing waits after 5 wrong tries. The wrong tries and the wait survive quitting Nouri, and no wait is longer than 15 minutes even if the clock moves back (#144). When a password has been set, a Keychain that can't be read (a locked phone) keeps settings locked, and it is read again when Nouri comes back to the front; a Keychain error never locks settings that were never locked (#145). It gates settings; it doesn't encrypt the diary. | ✅ |
| 33 | Hide screens: Portion Summary and Videos can be hidden. | Built (Me → Screens: "Show Insights" and "Show Learn") but hidden for now behind `FeatureFlags.screenToggles = false`. Flip the flag to bring it back. | ✅ |
| 34 | Install prompt for the home screen. | Nouri is a native app installed from the App Store or TestFlight, so there's nothing to prompt. | ➖ |
| 35 | Photo clean-up: photos shrunk, deleted from the device after 28 days. | Photos are resized to 1024 px JPEG when saved. Photos are kept by default. Me → Photos shows how many there are and their size, offers "Remove photos after 28 days" (runs `PhotoCleanup` at launch), and a button to remove photos older than 28 days now. | ✅ |
| 36 | On-device usage log dashboard: sessions, clicks, searches, errors, logging methods, most-logged meal, daily logging trend. | `UsageLog` (SwiftData `UsageEvent`, on device only, kept 180 days). Searches are counted, never stored as text. Me → Usage log shows all seven measures: your meals with their glyphs (most-logged first), the days you logged in the last 14 days, how you log, searches, then visits, buttons tapped, tabs and problems for bug reports. | ✅ |

## Product rules that sit alongside these

- Everything stays on the phone. No accounts, no network calls, except opening a video the person taps.
- Food is celebrated, not counted. Numbers live in Insights and Edit meal; Today stays joyful.
- Never shame: no streaks, no red failure states, and Pip is never sad.
- Pip is for fun: tap Pip for a kind little line, Pip sometimes daydreams about a food (in words, no emoji), and Me → Look and feel → Pip's look (collapsed until opened) picks Pip's character and color. Each character has its own voice: Puff bubbly, Blossom gentle, Heart cheerful, Pebble calm. Tapping Pip never comments on amounts.
- Ask Pip: long-press Pip on the main screens, use the Ask Pip button beside Water in Today's header (a row under the plate at accessibility text sizes), or the VoiceOver "Ask Pip" action (only where it opens the questions) for seven preset questions (veggies, fruit, protein foods, grains, dairy, how colorful the plate is, what would round out today). Each character has several openers per mood, so answers don't all start the same way. Groups an eating pattern leaves out (keto, paleo) are named as such, with no suggestion, even on a day with nothing recorded. "How colorful" counts only the pattern's groups (3 for paleo, 4 for keto) and only suggests those; "round out" says when every group in the pattern has reached its amount (#140). Pip answers only from foods recorded with amounts today, says so when there are none (photo, note or skipped days included), and never calls a day short. The detail line names the units (protein foods in ounce-equivalents, not grams of protein), the meals counted and whether the amounts are general or personal.
- The Diary shows the day's meals without a plate; the plate lives on Today.
- Calendar dates are stored as Gregorian yyyymmdd whatever calendar system the iPhone uses (#68).
- Water is celebrated, not measured: tap the drop on Today (or a Diary day) for "I had water", long press to say how much if you like. The drop grows with each splash and pops into a small wave once there's been enough for the day (from the DRI for water, by age, sex and life stage), with a note like "Nice work! You met your water for today." The amount itself is never shown. No goals or totals on screen. Optional "Water breaks" reminders repeat weekly (they never run out) with a different joke for each day and time.
- While the keyboard is open, the tab bar steps aside so it doesn't ride up on the keyboard.
- Me ends with the owner's Important Notice & Disclaimer, verbatim (docs/DISCLAIMER.md). Me → About Nouri says Nouri is free, with no ads, no tracking, and open source (MIT, © Cyclebyte LLC), credits Cyclebyte LLC (no personal name) with a link to nouri.cyclebyte.dev/about and the GitHub source, and lists data sources. Me → Privacy is the plain-language policy (docs/PRIVACY.md). Those two links open in Safari only when tapped.
- Settings for comfort: week starts on (Match iPhone, Sunday, Monday) for the Diary and month grid; pause all reminders; water breaks 2, 4 or 6 a day within a chosen window; Pip daydreams on/off; haptics on/off; show water; Simpler Today (no usual chips or hints); and a gentle backup card in Me (after 30 days without a backup, snoozed 14 days by "Not now", can be turned off). A backup counts only once the share sheet finishes sending or saving the file; making the file or cancelling doesn't. No notifications for backups.
- Restore from a backup (Me → Your data): the file is checked before anything changes (version, real dates, sensible amounts, readable photos). Unreadable records are counted and left out, and the preview shows exactly what restoring will do: new meals, foods, water, favorites, My foods, what's already here, and any same-name records kept both ways. A replace needs meals or water to replace with. Restoring twice changes nothing. Water keeps its exported calendar date. Photo pins only arrive with their own photo; a food already here on that same photo gets its missing pin back (#142). Files over 250 MB, or with more than 40,000 meals, 300 foods in a meal, 150,000 water entries, 5,000 favorites or 10,000 My foods, are refused before anything changes (#146); years outside 1–9999 and My foods IDs outside their range are left out (#147, #148). A restored photo must be a real image of at most 100 million pixels; larger than 2048 px or 3 MB, it is redrawn at 1024 px (#149). Matching stays fast for long files (#150). The profile is optional and restored only after the diary saves.
- Favorites and recipes: save the basket or a Diary meal as a favorite with a serving count; pin it; when used, choose servings had and adjust ingredients in the basket. Managed in Me → Favorites and recipes.
- My foods: add a food from a package label (name, what it's mostly, serving, optional calories, saturated fat and added sugars). Shown first in search; managed in Me → My foods.
- Search uses common sense: the plain food you typed comes first ("rice" → white and brown rice), and dishes that only contain it ("with", "and", mixed dishes) come after. Typing the dish ("spanish rice") still finds it first.
- Insights → This week: at most two kind observations from the days logged in the last 7 days (none under 3 days), each opening the meals behind it. Never a missed target. Food groups count from amounts added up per day (an eighth of a cup- or ounce-equivalent), and uneaten foods aren't regulars.
- Insights keeps missing days apart from zeros: the trend leaves a gap for days without amounts, averages use only days with foods recorded, and totals are labelled as recorded amounts. The frequency card is "Most logged"; saved favorites live in Me.
- After saving a meal, a small banner above the tab bar shows what landed, with Undo and a dismiss button, for about 6 seconds (longer with VoiceOver). It never blocks the app. The banner is opaque. Undo removes only that save's foods and puts back only what a later edit hasn't changed.
- Today has no separate meal chip: the plate ring picks the meal, and the Add button's ⋯ menu holds the meal list, "Log a recent meal" and "Didn't eat" (#133). At other than accessibility text sizes, the Add button sits in a fixed bar below the scrolling content, which fades out just above it (#126), and the plate is sized so all of it, Pip included, shows above that bar. At accessibility text sizes the Add button scrolls below the plate and its label wraps instead of cutting off (#136). Today and Insights keep a canvas backdrop behind the status bar. In the Add sheet, the save bar steps aside while you type until a food is chosen.
- "Didn't eat" is only offered for a slot with nothing in it; it never hides a photo, note or food.
- Today's greeting sits under the date ("Friday, December 11"), not a second clock. Before the first meal Pip waits awake; Pip sleeps only at night (10 PM to 5 AM) (#137). The daily-limit note sits on the surface color with a soft shape, not as a warning (#138).
- Photos picked from the library are read at no more than 2048 px, so a huge image can't exhaust memory (#151).
- Me → Usage log counts a meal only while it stands: "didn't eat" is counted on its own, and an undone save or undone "didn't eat" is taken back (#129). Buttons and errors are shown in plain words; an error's original text sits under Details with a Copy button (#130). The logging trend shows a meal glyph on each day with a meal and leaves other days blank, never an empty bar (#131). Each save and undo carries its meal's day, so an undo, including the Diary's "I did eat — add food", takes back only that day's save (#141).
- Follow `docs/DESIGN.md` for how things look. This file governs *what* the app must do.
