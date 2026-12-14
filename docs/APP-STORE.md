# App Store listing

Nouri 1.0 is live: https://apps.apple.com/us/app/nouri-by-cyclebyte/id6846930363 (app ID 6846930363).

What was entered in App Store Connect for Nouri 1.0. Character counts are checked against Apple's limits. Every claim here matches the app and the website (nouri.cyclebyte.dev); change both together.

## App information

| Field | Value |
|---|---|
| Name (30) | Nouri: Food Diary |
| Subtitle (30) | Celebrate every meal |
| Bundle ID | app.nouri.Nouri |
| SKU | nouri-ios-1 |
| Primary category | Health & Fitness |
| Secondary category | Food & Drink |
| Content rights | Contains no third-party content that needs rights. The food data is public USDA data; the Learn videos are links that open in YouTube. |
| Age rating | 4+. Every questionnaire answer is "None". Nouri gives general nutrition information, not medical treatment. |
| Copyright | 2026 Cyclebyte LLC |
| Price | Free |

## Version 1.0

**Promotional text (170)**

> Log meals by photo or search, watch the day's plate fill with color, and ask Pip about your day. No account, and your diary stays on your iPhone.

**Description (4000)**

> Nouri is a food diary that celebrates what you eat instead of counting it.
>
> Each meal you log adds color to the day's plate: fruit, vegetables, grains, protein foods and dairy. Pip, a small companion, keeps you company and answers questions about your day. There are no streaks and no guilt, and Today never shows a calorie count.
>
> LOG A MEAL YOUR WAY
> • Take a photo and tap each food in it
> • Search 6,752 USDA foods, with search that forgives typos
> • Pick a portion in everyday amounts, in quarter steps, or in grams
> • Describe a meal in your own words, or save a photo on its own
> • Six meal slots, from breakfast to an evening snack
> • Favorites, recipes and your own foods from a package label
> • Undo after every save
>
> YOUR PLAN
> • Six eating patterns: Dietary Guidelines, Mediterranean, Vegetarian, DASH, Paleo and Keto
> • Daily amounts from the Dietary Guidelines for Americans 2025–2030
> • Daily energy from the National Academies' 2023 equations
> • Eating windows of 12, 10 or 8 hours, if you want one
>
> INSIGHTS, WHEN YOU WANT THEM
> • Food groups against your own daily amounts
> • Saturated fat and added sugar limits
> • Trends, history and the foods behind each group
>
> PIP AND THE DAY
> • Four Pip characters, each with its own voice
> • Ask Pip seven questions about today
> • Water, celebrated rather than measured
> • Gentle meal and water reminders
> • Short Learn videos about the food groups
>
> YOURS, AND ONLY YOURS
> • No account and no sign-in
> • Your diary stays on your iPhone; nothing is sent anywhere
> • No ads, no trackers, no third-party code
> • PDF export, full backup and restore
> • An optional password for your settings
>
> MADE FOR EVERYONE
> • Text that grows to the largest sizes
> • VoiceOver labels and actions
> • Dark mode, the "evening plate"
> • Reduce Motion respected, and haptics you can turn off
>
> Nouri gives general nutrition information. It isn't medical advice; talk to a health professional about your own needs.

**Keywords (100 bytes, commas, no spaces after them)**

> food diary,meal log,nutrition,plate,portion,healthy eating,food groups,water,mediterranean,dash

**What's New**

> The first release of Nouri.

| Field | Value |
|---|---|
| Support URL | https://nouri.cyclebyte.dev/support/ |
| Marketing URL | https://nouri.cyclebyte.dev/ |
| Privacy Policy URL | https://nouri.cyclebyte.dev/privacy/ |

## App Privacy (the "nutrition label")

Answer **"No, we do not collect data from this app."** The result is **Data Not Collected**.

Why that's true, so the answer can be checked:

- Meals, photos, water, the profile and the usage log are stored only on the iPhone (SwiftData, UserDefaults and the Keychain). Nouri has no server and no account.
- Nouri contains no analytics, ads or third-party SDKs, and `PrivacyInfo.xcprivacy` declares no collected data and no tracking.
- Exports, backups and PDFs leave the phone only when the person shares them with the share sheet.
- The only network use is a link the person taps: a Learn video opens in YouTube or Safari, and About links open the website. Nouri itself sends nothing.

## Export compliance

`ITSAppUsesNonExemptEncryption` is `NO` in the build settings, so App Store Connect won't ask on each upload. Nouri uses encryption only to hash the settings password (PBKDF2) and store it in the Keychain, which is exempt.

## App Review notes

> Nouri needs no account and no sign-in. Everything is stored on the device. To see filled-in screens, log a meal from Today with the Add button: search for "rice", pick an amount and save. Me → Settings lock sets an optional password for the settings screens; there is no default password.

## Screenshots

The 6.9" iPhone set (1320 × 2868) is in `appstore/screenshots/`. App Store Connect scales it for smaller iPhones.

Six screens, in this order: Today ("Celebrate every meal"), search ("Find any food in a few letters"), portion ("Portions you can picture"), Ask Pip ("Ask Pip about your day"), Insights ("Numbers on request") and Diary ("Every meal in its place").

1. CI's "App Store screenshots" step takes clean screens on the 6.9" simulator (`NouriUITests/AppStoreScreenshotTests.swift`, 9:41 status bar, seeded meals) and uploads them as the `store-screenshots` artifact.
2. `node tools/appstore/compose.mjs <artifact folder>` adds the headlines and writes `appstore/screenshots/`. The headlines are in that script.

## Before submitting

- [ ] Signing: set the team (`DEVELOPMENT_TEAM`) in Xcode with Cyclebyte's Apple Developer account
- [ ] App Store Connect: create the app record with the bundle ID above
- [ ] Archive in Xcode, upload, and test the TestFlight build on an iPhone
- [ ] Record that run in `docs/QA-SMOKE.md` (#92)
- [ ] Fill in the fields above, upload the screenshots and submit for review
