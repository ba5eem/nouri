# Nouri

*For the love of food.* A native iOS food diary that celebrates what you eat instead of counting it.

**[Download Nouri on the App Store](https://apps.apple.com/us/app/nouri-by-cyclebyte/id6846930363)** · [nouri.cyclebyte.dev](https://nouri.cyclebyte.dev)

Every meal is a shape. Every day is a still life. Logging a food drops its MyPlate food-group shapes onto today's plate; the nutrition science lives one tap away for anyone curious.

- Native SwiftUI, iOS 17+
- Fully offline: all data stays on the phone (SwiftData), and the USDA FNDDS food database is bundled
- Rebuild of the Portion Size PWA with a new visual identity

<p align="center">
  <img src="docs/mockups/png/S1-Today-New.png" width="200" alt="Today, first meal of the day: an empty plate with Pip">
  <img src="docs/mockups/png/S2-Today-Returning.png" width="200" alt="Today, returning: food-group shapes on the plate">
  <img src="docs/mockups/png/S5-Celebrate.png" width="200" alt="Celebration after logging a meal">
</p>

![Nouri visual identity: food-group shapes, meal glyphs, Pip and the palette](docs/mockups/png/S0-Identity.png)

<details>
<summary>More screens</summary>

| Log: search | Log: portion | Diary | Insights |
|---|---|---|---|
| <img src="docs/mockups/png/S3-Log-Search.png" width="180" alt="Searching for a food"> | <img src="docs/mockups/png/S4-Log-Portion.png" width="180" alt="Choosing a portion"> | <img src="docs/mockups/png/S6-Diary.png" width="180" alt="Diary week view"> | <img src="docs/mockups/png/S7-Insights.png" width="180" alt="Insights"> |

These are the design mockups the app was built from (`docs/mockups/src` generates them). The app follows them closely; details have moved on since, such as Learn living in Me.

</details>

## Design

- [docs/DESIGN.md](docs/DESIGN.md): the visual identity (shapes, color, type, motion, screens)
- [docs/DESIGN_RESEARCH.md](docs/DESIGN_RESEARCH.md): the research behind it, with sources and license notes
- [docs/mockups/png](docs/mockups/png): approved mockups
- [docs/reference/portionsummary-pwa](docs/reference/portionsummary-pwa): screenshots of the original PWA, for feature parity

## Build

1. Open `Nouri.xcodeproj` in Xcode 16 or later.
2. Select the **Nouri** target → Signing & Capabilities → choose your team (change the bundle ID `app.nouri.Nouri` if it's taken).
3. Run on an iPhone or simulator with iOS 17+. `⌘U` runs the tests: MyPlate calculator, search, plate layout, bundled data, and SwiftData integration tests (logging, undo, travel, export). GitHub Actions runs the same suite plus a Release build on every push (`.github/workflows/ci.yml`).

## Layout

| Folder | What's inside |
|---|---|
| `Nouri/Model` | Foods, meals, SwiftData entries, the MyPlate calculator (ported from the PWA), search, plate layout |
| `Nouri/Design` | Theme, the shape grammar, Pip, the plate, hills, controls, haptics |
| `Nouri/Features` | Today, Logging, Diary, Insights, Me |
| `Nouri/Services` | Food database loader, profile store, meal writes, reminders, export, camera |
| `Nouri/Resources` | `foods.json` (USDA FNDDS, 6,752 foods), Bricolage Grotesque (SIL OFL), asset catalog, privacy manifest |
| `data/food-data-v3.json` | Source food data set, version 3 |
| `tools/build_food_db.py` | Rebuilds `foods.json` from `data/food-data-v3.json` |

## Data sources

- Food and portion data: USDA Food and Nutrient Database for Dietary Studies (FNDDS), public domain.
- Daily amounts: Dietary Guidelines for Americans 2020–2025, Appendix 3 (Tables A3-2 and A3-5); energy from the Dietary Reference Intakes EER equations.
- Food data set **version 3** (`data/food-data-v3.json`): the Portion Size export with nutrition re-checked against the USDA source files. Food-group amounts and added sugars come from USDA FPED; saturated fat from USDA FNDDS (2017–2018), matched by food ID and code.
  - The original export's `fat` field was FPED *solid fats*, not saturated fat; v3 keeps it only as an unverified legacy value.
  - 102 regional foods with no FNDDS code (96xxxxxx) have no saturated fat in the source; Nouri estimates it from the legacy solid-fat value × the median ratio for the food's category.
  - Two foods with no verified nutrition are left out: dragon fruit and cooked tree fern.

## Stored data

Meals, water, favorites and personal foods are stored with SwiftData under a versioned schema (now version 3) with a migration plan. See [docs/SCHEMA.md](docs/SCHEMA.md) before changing any `@Model`. The JSON export format is in [docs/DATA-EXPORT.md](docs/DATA-EXPORT.md).

## Requirements

[docs/REQUIREMENTS.md](docs/REQUIREMENTS.md) lists the 36 capabilities carried over from Portion Size and where each one lives in Nouri. Every change has to keep all of them.

## Free, no ads, no tracking, open source

Nouri is free, has no ads, collects no data and tracks nothing. See [docs/PRIVACY.md](docs/PRIVACY.md).

Designed and built by Cyclebyte LLC: [nouri.cyclebyte.dev/about](https://nouri.cyclebyte.dev/about). If you like this app, get in touch; we can build something for you.

## Website

[nouri.cyclebyte.dev](https://nouri.cyclebyte.dev) lives in `website/`: static HTML and CSS deployed to Azure Static Web Apps by `.github/workflows/website.yml`. See `website/README.md`.

## License

[MIT](LICENSE) © 2026 Cyclebyte LLC. The Bricolage Grotesque font keeps its SIL Open Font License, and the USDA FNDDS data is public domain.

Nouri is not medical advice. See the [Important Notice & Disclaimer](docs/DISCLAIMER.md).
