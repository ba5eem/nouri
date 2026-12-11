# Portion Size — Design Identity

*For the love of food.*

Status: **proposal for approval**. Nothing here is implemented yet. It is based on the evidence in [DESIGN_RESEARCH.md](DESIGN_RESEARCH.md). The benchmark is Headspace's craft, not other food trackers.

---

## 1. The idea

> **Every meal is a shape. Every day is a still life.**

Food is represented by **soft shapes**: one family per food group, each with its own color. When you record a meal, its shapes drop onto **today's plate**, settle with a spring and a soft haptic, and become part of a composition that is different every day. By evening you have a small abstract still life of everything you enjoyed. Over a month you have a gallery.

This gives Portion Size what every benchmark app has: a **signature element recognizable without the name** (§2.1). It turns the most repetitive act, logging, into the moment you add color to a picture. And it carries real nutrition data invisibly, because the shapes *are* the MyPlate food groups.

**Design principles**

1. **Joy first, numbers on request.** Logging never shows a calorie count in the moment. The science lives one tap away in Insights.
2. **One primary action per screen.** Today: add food. Diary: revisit. Insights: explore. Me: adjust.
3. **Shapes carry meaning; color carries mood.** Each food group has a shape *and* a color, so the system never relies on color alone.
4. **Alive, never busy.** Things breathe slowly at rest and move with intent when touched.
5. **Never punish.** No withering, no red, no "over". Rest days are part of the design.
6. **Speak in the user's voice.** Short, warm, specific. The science voice is precise and plain.

---

## 2. Signature system

### 2.1 Food-group shapes

All shapes come from **one shape grammar**: a rounded star defined by `points`, `innerRatio` (inner radius ÷ outer radius) and `rounding` (0–1 corner smoothing), drawn in a unit square. This is our own implementation of a well-known geometric idea; no code is borrowed (see the research license table).

| Food group | Shape name | Grammar | Fill | Ink (text/icons on fill or cream) | Slab (press depth) |
|---|---|---|---|---|---|
| Fruit | **Blossom** | 6 points · 0.72 · 0.55 | Raspberry `#E37083` (light tint Blush `#F296BD`) | `#561520` | `#D93D57` |
| Vegetables | **Clover** | 4 points · 0.55 · 1.0 | Meadow `#A8BF8A` (deep Forest `#267F53`) | `#3F4D2D` | `#8BA962` |
| Grains | **Sunny** | 12 points · 0.86 · 0.35 | Sunshine `#FFCB7C` (light tint Butter `#F2D88F`) | `#825107` | `#FFB33F` |
| Protein | **Pebble** | 3 points · 0.80 · 0.9 (a soft rounded triangle) | Periwinkle `#99B7F5` | `#17429B` | `#6190F0` |
| Dairy | **Puff** | 8 points · 0.88 · 1.0 | Lavender `#D5C6E7` (alt Spring sky `#89B7C2`) | `#694594` | `#B59BD5` |
| Other (oils, sweets, drinks) | **Drop** | teardrop (2 points, asymmetric) | Papaya `#FFB876` (deep Tangerine `#F5793B`) | `#814207` | `#FF9839` |

- Shape **size encodes portion**: area scales with the food's cup- or ounce-equivalents, clamped so a sprinkle is still visible and a feast doesn't cover the plate.
- Every outline gets a tiny **breathing wobble** at rest: each bézier handle drifts with slow noise (amplitude ≤ 4 % of size, ~20 s period). No two shapes ever look stamped.
- Mixed foods (adobo and rice) produce **several shapes** in proportion to their groups.

### 2.2 The plate

- A large cream disc (`#FFFDF7`, a step lighter than the canvas) with a soft two-layer shadow. It is the hero of Today.
- **Layout:** shapes are placed by a **seeded** packing (the seed is the date), so the same day always re-renders identically. Placement spirals out from the center. Shapes may overlap slightly, with a small random rotation (±12°).
- **Empty plate (new user, or a new day):** the plate shows six faint **meal glyphs** arranged like a clock face, with the current meal gently pulsing. It's beautiful with zero history and needs no photo placeholders.
- **With a photo:** the user's photo sits in the center, clipped to a large Puff mask, and the food shapes orbit it.

### 2.3 Meal glyphs and the ambient day

The six meal slots stay exactly as in the current app. Each has a glyph (from the same grammar) and an **ambient tint** that the Today background drifts toward as the day moves on.

| Meal | Glyph | Ambient tint (canvas → tint, 0–12 % blend) |
|---|---|---|
| Breakfast | Sun (circle with a 16-point soft rim) | Butter `#F2D88F` |
| Morning snack | Small Sunny | Papaya `#FFB876` |
| Lunch | Arch (half-pill) | Spring sky `#89B7C2` |
| Afternoon snack | Small Blossom | Blush `#F296BD` |
| Dinner | Crescent | Periwinkle `#99B7F5` |
| Evening snack | Twinkle (4-point star) | Lavender `#D5C6E7` |

The background is three **slow layered hills** whose loops are deliberately out of phase (12.3 s, 12.0 s, 11.4 s), each in a 6–12 % tint of the current meal's color. With Reduce Motion on they are static.

### 2.4 Pip, the companion

A small abstract character made from a **Puff** shape with two dot eyes and one mouth path. It's built from the same primitives as the UI (the Duolingo lesson), so it never looks like clip art.

- Pip lives at the edge of the plate. It looks toward a new shape as it lands and does a little chew (the mouth interpolates content → delighted → content).
- **Pip is never sad, disappointed or hungry.** Its range of expressions runs from calm to delighted, nothing lower.
- It speaks rarely and only in the user's voice ("Lunch — logged. That looked good.").
- It can be turned off in Me. The app still works and looks complete without it.

---

## 3. Color

### 3.1 Palette: your 13 colors, given roles

| Token | Hex | Role |
|---|---|---|
| `canvas` | `#F7F2E6` warm cream | Background of every screen |
| `surface` | `#FFFDF7` | The plate, sheets, raised areas |
| `ink` | `#202020` soft black | Primary text (14.6 : 1 on canvas) |
| `ink2` | `#5E5A52` | Secondary text (6.1 : 1 on canvas) |
| `line` | `#202020` at 8 % | Hairlines (used sparingly) |
| Food-group fills, inks and slabs | see §2.1 | Shapes, chips, data |
| `primary` | Soft black `#202020` on cream; text `#F7F2E6` | The single primary action. It's neutral so food colors stay the stars. |
| `forest` | `#267F53` | Brand accent for large text and icons only (4.4 : 1 on canvas: **not** for body text). White on forest is 4.95 : 1. |

**Contrast rules (computed, WCAG 2.x):**
- Every pastel fill has a **same-hue ink** that is ≥ 4.5 : 1 on the fill *and* on cream (values in §2.1). Text on a colored shape always uses that shape's ink, never black-on-everything.
- Soft black on any of the pastels is also ≥ 5.4 : 1 (lowest: Raspberry 5.4).
- Never put pastel text on cream (1.25–2.7 : 1).

**Gradients.** Only 2-stop **analogous** pairs (e.g. Blush → Raspberry, Butter → Sunshine, Lavender → Periwinkle), used on large shapes and the celebration moment. Never rainbow gradients.

**Dark mode ("evening plate").** Canvas `#1C1A17` (warm black), surface `#26231F`, ink `#F7F2E6`. Food fills keep their hue at about 85 % saturation, and inks become the light fills. Pip's eyes become cream.

### 3.2 Color behavior

- **Time of day sets the ambient tint** (§2.3). Colors drift with a non-overshooting ease; they never spring.
- **Choosing a meal spreads its color from the touch point** across the logging sheet (a circular reveal, 350 ms).
- **Swiping between days in Diary** interpolates the background between each day's dominant food color.

---

## 4. Typography

| Role | Typeface | Why |
|---|---|---|
| UI and body | **SF Pro Rounded** (system, `.design(.rounded)`) | Friendly and legible, free on Apple platforms, perfect Dynamic Type support, no bundle cost. Its rounded terminals echo the soft shapes. |
| Display (brand moments only) | **Bricolage Grotesque** (SIL Open Font License, bundle the variable font) | Characterful, slightly quirky contemporary grotesque. Its optical-size axis lets big moments feel expressive while small sizes stay calm. Not a serif, not a menu. |
| Numbers | SF Pro Rounded with `.monospacedDigit()` | Numbers count up with `.contentTransition(.numericText())` without jitter. |

**Type scale** (pt, mapped to Dynamic Type styles so everything scales):

| Style | Font | Size / line height | Weight | Dynamic Type base |
|---|---|---|---|---|
| Display | Bricolage, opsz 96 | 40 / 44, tracking −2 % | 800 | `.largeTitle` |
| Title | Bricolage, opsz 48 | 28 / 32, −1 % | 700 | `.title` |
| Headline | SF Rounded | 20 / 25 | Semibold | `.title3` |
| Body | SF Rounded | 17 / 24 | Regular | `.body` |
| Callout | SF Rounded | 15 / 20 | Medium | `.callout` |
| Caption | SF Rounded | 13 / 17 | Medium | `.caption` |

Rules: at most one Display line per screen; no italics except quoted food names in the user's own notes; sentence case everywhere.

---

## 5. Layout, spacing and form

- **Spacing scale** (4 pt base): 4 · 8 · 12 · 16 · 24 · 32 · 48. Screen side margins: 20.
- **Fewer rectangles.** Organic shapes carry content. Where a container is needed (sheets, the tab bar), use continuous corners: 32 on sheets, 28 on the tab bar, 22 on chips.
- **No borders and no harsh shadows.** Depth comes from (a) the slab under pressable things and (b) a two-layer soft shadow on the plate and floating bar: `0 1 2 / 4 %` plus `0 16 32 / 10 %` of `#202020`.
- **Touch targets** are at least 44 × 44 pt. Safe areas are respected, with the home indicator kept clear.

---

## 6. Components

**Primary action button ("Add").**
- A soft-black **Sunny-rim pill** with a camera glyph inside it on the right: one button with two hit zones (main = describe or search, right = photo). It has a slab underneath.
- **It morphs by meal:** its leading glyph changes shape (sun → arch → crescent…) with an arc-length-resampled morph (bouncy spring).
- **Tapping it melts it into the logging sheet**: a gooey transition, with a blur that peaks mid-way followed by an alpha threshold. This is the signature transition. With Reduce Motion on, it's a crossfade.

**Food chip.** A food-group shape icon, the food name, and a portion hint. It sits on a slab of the group's slab color and presses down 3 pt. When picked, the chip's shape flies to the plate preview at the top of the sheet.

**Portion picker.** A horizontal dial of real household portions (small 101 g · medium 118 g · large 136 g · 1 cup sliced 150 g). The shape preview **grows and shrinks live** with the selection, plus a light haptic on each detent.

**Tab bar (custom).** It floats 12 pt above the home indicator: a frosted cream capsule with four destinations (Today · Diary · Insights · Me). The active tab's indicator is **that tab's own soft shape** behind the icon, and it **morphs** into the next tab's shape when you switch (bouncy spring). The label shows for the active tab only. Content fades out beneath the bar. Every indicator is a whole, closed shape: Today = sunny, Diary = puff, Insights = pebble (green), Me = blossom. The clover was dropped for Insights because it read as a plus sign. Insights and Learn can be hidden in Me → Screens (REQUIREMENTS #33).

**Today's empty state** follows `mockups/png/S1-Today-New.png`. The six meal glyphs ring the plate, the current meal has a dotted halo, and "Today's plate / fills up as you eat" sits in the middle. Pip sleeps on the rim. Once food lands, the glyphs move out to the rim band and the shapes take the middle.

**Appearance** defaults to Light. Dark and Match iPhone are options in Me.

**Sheets.** Cream surface, 32 pt corners, a grabber, and detents (medium/large). Content staggers in at 50 ms per item, up to 8 items.

**Celebration moment** (after Done):
- The sheet melts back into the plate, and Pip on Today hops and cheers.
- A small banner in the meal's color rises above the tab bar: a tiny Pip, the group shapes popping in, "Lunch logged" and one line of copy. **No numbers.**
- Shapes pop in sequence with one soft haptic each and a success haptic at the end (haptics follow the Me setting; Reduce Motion fades instead).
- The motion takes 1.2 s or less. The banner never blocks: the app stays usable underneath, and nothing is modal.
- Undo and a dismiss button stay for about 6 seconds (twice as long with VoiceOver), then the banner slips away. Undo only affects the save it belongs to.

---

## 7. Motion

| Token | SwiftUI | Used for |
|---|---|---|
| `snappy` | `.spring(response: 0.28, dampingFraction: 0.72)` | Presses, chips, toggles |
| `bouncy` | `.spring(response: 0.45, dampingFraction: 0.62)` | Shapes landing, morphs, tab indicator |
| `gentle` | `.spring(response: 0.6, dampingFraction: 0.9)` | Layout changes, disclosure, sheets |
| `effect` | `.easeOut(duration: 0.2)` | Color and opacity. **Never springs, never overshoots.** |
| `ambient` | 11.4 / 12.0 / 12.3 s loops, sine in-out | Background hills |
| `breath` | Noise, ~20 s period | Shape and plate wobble |
| `stagger` | 50 ms per item, max 8 | Lists, results, celebration |

**Rules.**
- Things that move may bounce; colors never bounce.
- Gestures hand their release velocity to the spring.
- Nothing loops faster than 4 s at rest.
- **Reduce Motion** turns morphs, gooey effects and hills into 0.2 s crossfades, and the breathing stops.

**Haptics.**
- Shape lands: soft impact, intensity scaled by portion size.
- Meal completed: success.
- Portion detents: selection.
- **Never** a warning or error haptic in relation to food.

---

## 8. Screens (blueprint for the next mockups)

**Today, new user.**
- Ambient hills in the current meal's tint.
- A greeting in Headline ("Good morning").
- The empty plate with six faint meal glyphs, the current meal gently pulsing, and Pip asleep at the edge of the plate (it wakes at the first log).
- The Add button labeled with the suggested meal ("Add breakfast"). Tapping the meal name lets you switch slots.
- Below it, one line: "Snap it, search it, or describe it." That's the only instruction.

**Today, returning.**
- The same layout, but the plate holds the day's composition so far.
- A small horizontal row of today's meals (glyph + first food) sits under the plate. Tap one to edit.
- "Your usuals" appears **only** when the suggested meal is one you usually repeat (progressive disclosure), as up to 3 food chips. Tapping one logs it immediately with an undo toast.

**Logging (sheet).**
- The color spreads in from the meal.
- A search field with on-device fuzzy search over the 6,754 USDA foods, and **recents and usuals first**.
- Results as food chips; pick → portion dial → Done.
- The camera opens full-screen only when chosen. The captured photo becomes the plate's centerpiece.

**Diary.**
- Days swipe horizontally, and the background interpolates by each day's dominant color.
- Each day shows its still life at the top, then its meals, with user photos clipped in soft shapes.
- A month view shows a **calendar of tiny still lifes**: no checkmarks, no streak counter.

**Insights: "The science behind your plate."**
- **Plate balance:** a large plate divided by food group in the MyPlate proportions for the user's plan (USDA or Mediterranean, from the existing calculator). Each segment fills with a **wavy fill that calms (amplitude → 0) once the group is met**. Amounts are in cup- and ounce-equivalents, with "about" language.
- **Energy:** a soft "usual range" band (from the existing DRI calculation) with today's dot inside it. It never turns red; above the band just reads "a bigger day."
- **Limits** (saturated fat, added sugar): gentle meters with plain facts and the source named (USDA/DGA). No invented scores.
- **Patterns:** a week strip of still lives and "What you've enjoyed most" (top foods by count).
- All numbers count up in tabular figures. Everything here is optional, so nothing on Today depends on it.

**Me.**
- Profile (age, sex, height, weight, activity, pregnancy and breastfeeding, plan), reminders for the six meals, units, Pip on/off, export.
- Existing functionality is preserved, and it's styled with the same chips and sheets.

---

## 9. Voice

- **In the user's voice**, short: "Breakfast — done." · "Tasty." · "Usual lunch?"
- **Never:** good/bad food, cheat, guilt, burn, earn, over, fail, streak lost.
- **Science voice:** "You've had about 1 of 2 cups of fruit today." · "Most adults on your plan aim for about 2½ cups of vegetables." State facts with their basis, and say "about".
- No marketing copy inside the app.

---

## 10. Accessibility checklist

- Text contrast is ≥ 4.5 : 1 everywhere (pairs in §2.1 and §3.1). Forest green is for large text only.
- Shape plus color for every food group, so nothing depends on color alone. VoiceOver labels describe the plate in words ("Today's plate: fruit, grains, a little dairy").
- Dynamic Type up to AX5. The plate shrinks and the meal list becomes primary at large sizes.
- Reduce Motion and Reduce Transparency are fully honored (the frosted bar becomes solid cream).
- All gestures have button equivalents.

---

## 11. What makes this original (and what it deliberately is not)

- **Borrowed principles, not interfaces:**
  - Headspace: emotion through shape, a calm living background.
  - Duolingo: characters and UI built from the same primitives; tactile slabs.
  - Waterllama: progress as filling something lovable, collection.
  - Finch and Gentler Streak: no punishment, ranges instead of targets, a guiding voice.
  - Stoic: restraint and ritual moments.
  - Bears Gratitude: design in journey order, speak in the user's voice.
- **Ours:** the food-group shape alphabet, the daily still life, the meal-morphing Add button that melts into logging, Pip, and the calming wavy fills.
- **Not:** a macro dashboard, a cookbook, a menu, a dark neon "wellness" app, drawn food, or a streak machine.

---

## 12. Decisions needed from you before mockups

1. **Pip:** keep the companion, or go fully abstract (shapes only)?
2. **Display face:** Bricolage Grotesque, or try one alternative (e.g. a rounded display face) side by side?
3. **Monthly gallery and collection:** is a long-term "gallery of plates" the right reward, or keep it lighter?

When these are settled, the next step is mockups of the four screens in §8 in this identity. The production app stays untouched until you approve those.
