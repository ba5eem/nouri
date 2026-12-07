# Nouri

*For the love of food.* A native iOS food diary that celebrates what you eat instead of counting it.

Every meal is a shape. Every day is a still life. Logging a food drops its MyPlate food-group shapes onto today's plate; the nutrition science lives one tap away for anyone curious.

- Native SwiftUI, iOS 17+
- Fully offline: all data stays on the phone (SwiftData), and the USDA FNDDS food database is bundled
- Rebuild of the Portion Size PWA with a new visual identity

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
| `Nouri/Resources` | `foods.json` (USDA FNDDS, 6,754 foods), Bricolage Grotesque (SIL OFL), asset catalog |
| `tools/build_food_db.py` | Rebuilds `foods.json` from the Portion Size food data |

## Data sources

- Food and portion data: USDA Food and Nutrient Database for Dietary Studies (FNDDS), public domain.
- Daily amounts: Dietary Guidelines for Americans 2020–2025, Appendix 3 (Tables A3-2 and A3-5); energy from the Dietary Reference Intakes EER equations.
- The original data's `fat` field is USDA FPED *solid fats*, not saturated fat. Nouri uses real saturated fat from USDA FNDDS (`tools/fndds_satfat.py`), matched by food code; 103 regional foods without an FNDDS match are estimated from solid fats. Added sugar is FPED added sugars.

## Requirements

[docs/REQUIREMENTS.md](docs/REQUIREMENTS.md) lists the 36 capabilities carried over from Portion Size and where each one lives in Nouri. Every change has to keep all of them.
