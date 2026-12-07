# Portion Size — Design Research

*December 2026. Research phase before any new mockup. Nothing in the production app was changed and no dependencies were installed.*

## 0. How this research was done

| Source | Method |
|---|---|
| 9 repositories + 4 from the `animate-react-native` org | Shallow-cloned into a scratch folder outside the project. I read the **source code**: components, tokens, shape math, animation curves and gesture handlers. The READMEs were used only to find my way around. |
| Headspace, Waterllama, Finch, Stoic, Duolingo, Gentler Streak (+ Bears Gratitude, an Apple Design Award winner in the same space) | Web research: Apple's "Behind the Design" articles, brand case studies, App Store listings and third-party UX teardowns. Sources are listed in §5. **Limit:** I could not install or screen-record the apps from this environment. Any observation not backed by a cited source is marked *(observed / to verify on device)*. |
| Your original inspiration (health-score app, Tutti Frutti palette, Let's Do This artwork, Mombo, Bloom coffee journal) | Re-read your written analysis of each image from the reset brief, and the 13-color palette taken from them. |

### License check (before reusing anything)

| Repository | License | What we may do |
|---|---|---|
| ShinChven/m3-expressive | **No license file** (all rights reserved) | Study only. Do not copy code. The *ideas* (shape morphing, spring tokens) are reimplemented from scratch. |
| animate-react-native/* (stagger, marquee, accordion, skia-loaders) | MIT | Reuse is allowed with attribution. React Native code does not port to SwiftUI anyway; we take the techniques. |
| wcandillon/can-it-be-done-in-react-native | MIT (© 2019 William Candillon) | Same: allowed with attribution; techniques only. |
| heylinda/heylinda-app | **AGPL-3.0** | Ideas only. **Never copy code**: AGPL would force the whole app open-source. |
| elsahib/React-Native-Animation-with-skia | **No license file** | Study only. |
| weihang369/nourish | **No license file** | Study only. |
| greyscriptdg/AuraMood | MIT | Allowed; nothing worth reusing. |
| Axdliu/AmbientKit | MIT | Allowed; techniques only. |
| Shopify/restyle | MIT | Allowed; architecture idea only (we are in Swift). |

Portion Size is a native Swift app, so **no code from these repositories will be pasted in**. Every technique below gets rewritten in SwiftUI or Canvas. Brand assets (Duo the owl, Headspace characters, Yorhart, Finch's bird, the llamas) are off-limits as references for anything but principles.

---

## 1. Repository findings: what the code actually does

### 1.1 m3-expressive (Material 3 Expressive, web port)
Files read: `src/shapes/materialShapes.ts`, `morph.ts`, `polygon.ts`, `components/LoadingIndicator.tsx`, `Progress.tsx`, `ButtonGroup.tsx`, `Navigation.tsx`, `styles/tokens.css`, `styles/components/button.css`, `theme/scheme.ts`.

- **A named library of 35 organic shapes**, all built from one primitive: a *rounded polygon* (vertices + per-vertex corner rounding), normalized to the unit square. "Cookie-9" is a 9-point star with heavy rounding, "sunny" is a 16-point gentle burst, plus "clover", "flower", "puffy" and "soft-burst". Variety comes from a few parameters: number of points, inner radius and rounding. **Technique:** *a shape grammar, not drawn assets.* One function produces a whole recognizable family.
- **Shape morphing** (`morph.ts`): both outlines are resampled to 120 points evenly spaced by arc length. The second shape is cyclically shifted so matching parts travel the shortest distance, then points are interpolated each frame. That's why morphs look like one object changing rather than a cross-fade.
- **Loading indicator** morphs through 7 shapes every 650 ms with a spring (damping 0.6, stiffness 200) while the whole group rotates once every 4.67 s. Waiting becomes a small show.
- **Wavy progress**: the active track is a sine wave (default amplitude 3 px, wavelength 40 px) that travels one wavelength per second. **The amplitude goes to 0 below 10 % and above 95 %**, so the wave calms as the task completes. This is directly usable as a non-judgmental "filling" metaphor.
- **Spring tokens split into two kinds.** *Spatial* springs (position, size, corners) overshoot, e.g. `cubic-bezier(0.38, 1.21, 0.22, 1)` over 500 ms. *Effects* springs (color, opacity) never overshoot. **Rule worth stealing:** things that move may bounce; colors never bounce.
- **Press morph**: buttons shrink their corner radius while pressed (pill → rounded square), and in a button group the pressed button grows 15 % while its neighbours shrink to make room. That's tactile feedback without a shadow.
- **Navigation**: the active destination gets a pill "indicator" behind the icon, with the option to show the label only for the selected item.

### 1.2 can-it-be-done-in-react-native (William Candillon)
Episodes read: `season5/Headspace`, `season4/Duolingo`, `season4/Reflectly`, `season4/PhilzCoffee`, `season3/AppleActivity`, `bonuses/feedback-animation` (plus the file lists of Bedtime, Rainbow and the tab bars).

- **Headspace "living blob"** (`Headspace.tsx`). A circle is drawn as 4 cubic béziers with the standard handle constant 0.5523. Each handle is perturbed by its own **2D noise** stream (amplitude 0.2, very slow: clock/20000), and the shape rotates (clock/2000). Result: an organic shape that is always alive but never repeats. A play↔pause icon morphs inside it (flubber path interpolation, 450 ms).
- **Headspace background**: 3 layered hills (quadratic curves) in analogous teal/blues (`#60d1b9`, `#2ab8aa`, `#3a9dbb`, `#2a7fb8`) rise and fall with an in-out sine easing. **Their loop lengths are 4100, 4000 and 3800 ms**, deliberately unequal, so the composition never repeats exactly. That's how calm "aliveness" is made cheaply.
- **Duolingo chunky button**: a darker slab of the same hue (`#1B9A00` under `#59CB01`) sits behind the face, 5 px lower, with a 16 px radius. Pressing pushes the face down onto the slab. The progress bar has a thinner, lighter **highlight stripe** inside the fill (`#7AD633` on `#58CC00`), which reads as glossy and three-dimensional with zero shadows. Draggable word chips carry the gesture's **release velocity** into their springs, so they feel thrown, not teleported.
- **Reflectly color picker**: each swatch is a 2-stop analogous gradient (e.g. `#FC727B → #F468A0`). Choosing one **spreads the color outward from the touch point** to fill the screen, and the snapping uses the gesture's velocity.
- **Philz Coffee**: the screen background **interpolates between product colors as you scroll** (`interpolateColor` on scroll offset). Cards scale on entry. Navigation feels like moving through color.
- **Apple Activity**: rings use an angular (conic) gradient. When a ring passes 100 %, it keeps going and a small shadow is drawn at the cap so the overlap stays readable.
- **Feedback face**: a mouth path is interpolated from "terrible" to "great" (d3-interpolate-path) as a slider moves. **One path, infinite expressions.**

### 1.3 animate-react-native (MIT)
- **stagger**: children enter in sequence (50 ms apart, 400 ms fade-in-and-rise) and exit in reverse. Staggered entry is the cheapest way to make a screen feel choreographed.
- **accordion**: height changes animate with a single spring (`damping 80, stiffness 200`) applied to *layout*, so siblings glide instead of jumping. That's progressive disclosure without layout shift.
- **skia-loaders**: 20 particle-trail loaders with particles following a curve and faint "ghost path" outlines behind them. Opacity is pre-baked into sprite levels for performance.
- **marquee**: infinitely scrolling content on the UI thread.

### 1.4 React-Native-Animation-with-skia (study only)
- **LiquidPopup**: the button "melts" into the panel. The effect is a blur that peaks mid-transition (`0 → 30 → 0`) followed by a **color-matrix alpha threshold** (alpha × k − bias) that turns blurred overlapping edges into one gooey surface. This is the classic metaball trick, and our primary action could use it (see DESIGN.md §6).
- **ActionSlider** (slide to confirm), **WaveText** (characters change color in a cascade with a per-index delay), **PullRefresh** (custom refresh art driven by a progress threshold, then a spring), **ScrollStoryboard** (scroll-progress-driven entry and exit), **CardReel** (cards scale and fade with viewport position).

### 1.5 nourish (study only): the one food-tracker reference
- **Good architecture**: raw `--nr-*` tokens mapped to semantic roles (canvas, surface 1–3, ink 1–3, line, brand). The macro palette is "validated for color-vision-deficiency separation in both themes." Shadows are two-layer (a tight contact shadow plus a long soft one). Easing tokens: `ease-out-expo (0.16,1,0.3,1)` and `ease-spring (0.34,1.56,0.64,1)`.
- **Good details**: a floating frosted tab bar with a shared-layout pill that springs between tabs; content fades out beneath the bar; numbers count up in **tabular figures so the width never jitters**.
- **What to avoid**: the product is a *macro dashboard*: calorie bar charts, weight line chart, adherence heatmap, food "score badges". That is exactly the clinical, judgmental register you've ruled out. **nourish shows how a well-built food tracker still feels like homework.**

### 1.6 AuraMood (MIT)
- The mood selection crossfades an oversized, blurred, 30 %-opacity "aura" behind the whole UI (600 ms), and the selected emoji pops with a timing-then-spring scale. **The idea that app state sets the ambient color is good.** The colors are stock saturated defaults (`#FFD700`, `#FF69B4`), which is what *not* to do.

### 1.7 AmbientKit (MIT)
- The **glow recipe**: a large blurred halo (blur ≈ 12 % of size) plus a small crisp core. Confetti and particles use a **seeded random generator**, so an effect is repeatable and testable. Every particle component honors **reduced motion**.
- Its palettes ("aurora", "cosmic", "midnight") are dark neon. Wrong tone for food. *Lesson: ambient effects must stay in service of content.*

### 1.8 heylinda (AGPL: ideas only)
- A meditation app: home with a daily quote, a player, a **Completed screen** (a full-bleed color moment after each session), and stats with a **calendar of practice days**, total sessions, minutes and streak. Visually plain (one indigo `#463FB0` plus grays, Space Mono). *Lesson: the structure of "do it, then get a celebration moment, then see it on a calendar" works even when the visuals are basic.*

### 1.9 Shopify Restyle (MIT)
- The theme is the single source of truth: `colors` (semantic names mapped to a palette), `spacing` (s/m/l/xl), `textVariants` (header, body…), and breakpoints. TypeScript **refuses any color not defined in the theme**. *For Swift, the same discipline: a `Theme` type with semantic `Color`, `Font` and `Spacing` tokens, and no raw hex values in views.*

---

## 2. Product findings: Headspace, Waterllama, Finch, Stoic, Duolingo, Gentler Streak

| App | What it does right (with source) | Transferable principle |
|---|---|---|
| **Headspace** | Its 2024 identity refresh kept an **illustration-led system** but widened the characters' expressions to include stress, sadness and contentment as well as joy. A **custom typeface** (Colophon Type Foundry) has curves that echo the Headspace smile. The guidelines are "structured but open," with illustration at the core (Print, Design Compass, Standards). The app famously pairs flat, round, faceless-to-simple characters with a warm orange and many accents *(observed)*. | **Emotion through shape, not literal pictures.** One smile-derived curve runs through the logo, type and characters. Feelings are drawn; content is not. |
| **Waterllama** | 2022 App Store Award winner and Apple Design Award finalist. Collectible characters "fill up" as you drink; users say the characters "motivated me to fill them up." A reviewer: it "doesn't make you feel guilt by causing a plant to wither" (App Store). | **Progress as filling something lovable.** No punishment state. **Collection** gives a repeated act a long arc. |
| **Finch** | A pet bird grows through life stages as you complete tiny self-care tasks; quick tasks keep it usable on bad days. A **Pause mode** lets you take a break without losing the streak. Widgets drive daily re-entry. Third-party estimates put D1/D7 retention at about 54 %/37 % (Deconstructor of Fun, Appbot, Slate; directional only). | **Make the smallest unit of progress tiny.** Breaks are allowed without loss. A companion makes the habit relational rather than numerical. |
| **Stoic** | Editors' Choice. Reviewers praise a nearly all black-and-white, "deceptively simple" interface with typography suited to calm reading; morning and evening prompts (MobileSyrup, App Store). | **Restraint as luxury.** Ritual moments (morning and evening) structure the day, and typography carries the mood when color steps back. |
| **Duolingo** | The 2019 refresh (Johnson Banks + Fontsmith) introduced a bespoke display face, **Feather Bold**, plus **DIN Next Rounded** for UI. **Duo was rebuilt from circles, semicircles and pills** so he is easy to animate. Flat fills; a palette taken from the mascot; color used liberally (Creative Bloq, Design Week, Canny). Chunky slab buttons and glossy progress bars (code above). | **Build the character and the UI from the same few geometric primitives.** A display face for personality, a rounded workhorse for UI. Tactility via slabs, not shadows. |
| **Gentler Streak** | 2024 Apple Design Award (Social Impact). It "meets people where they are." "Statistics are just numbers. Without knowing how to interpret them, they are meaningless." Data in "simple, easy-to-understand charts" with a "colorful, approachable design." The abstract mascot **Yorhart** ("your heart") voices the app. The monthly summary favors progress over comparison. The original prototype "guided but it didn't push" (Apple Developer). | **Interpret, don't just display.** Ranges, not targets. An abstract mascot voices encouragement. Never push. |
| *Bears Gratitude* (bonus) | 2024 Apple Design Award, Delight and Fun. "The art drives everything." It was designed "in the same order that users experience it." Nonstandard card-flip home; prompts written in the user's own voice (Apple Developer). | **Design in the user's journey order.** Speak in the user's voice. A nonstandard interaction is fine if it's the *first* thing people want to touch. |

**What every one of them shares:**
1. A **signature visual element** you would recognize with the name removed (Headspace's characters, Duo, the llamas, Yorhart, Finch's bird, Stoic's monochrome).
2. **The repeated act is tiny and gets an immediate, physical reward** (a fill, a bounce, a growth stage).
3. **Long arcs on top of short loops**: collection, growth, monthly summaries.
4. **No punishment**: pauses, rest days, nothing withers.
5. **Data is translated into meaning** before it's shown.

---

## 3. Your original inspiration, re-read through the code findings

| Reference | Principle you named | How the research makes it concrete |
|---|---|---|
| Health-score app | Cream canvas, organic imperfect shapes, harmonious pastels, approachable data | Rounded-polygon shape grammar (§1.1) + noise-perturbed outlines (§1.2) = **imperfect but systematic** shapes. Wavy progress that calms when complete (§1.1) = approachable data. |
| Tutti Frutti colors | Multicolor identity; colors interact | Reflectly-style 2-stop analogous gradients; Philz-style background interpolation between colors; **every color gets a same-hue ink and a slab** (Duolingo), so many colors stay legible and tactile. |
| Let's Do This artwork | Confident, unexpected organic geometry; not a component library | A **shape family per food group**, composed freely on a canvas rather than placed in cards. |
| Mombo | One screen, one question, one primary action | One morphing primary button that liquid-expands into logging (§1.4). Everything else is staggered in only when relevant (§1.3). |
| Bloom coffee journal | An ordinary utility elevated; personality in every detail | Press morphs, velocity-carrying springs, tabular counting numbers, a celebration moment after each meal (§1.8), and a recognizable signature element. |

---

## 4. Reusable techniques, prioritized for Portion Size

Each technique is rated for **impact** (emotional and brand) versus **cost** (SwiftUI effort). SwiftUI equivalents are named so this stays buildable.

| # | Technique | Source | Use in Portion Size | SwiftUI route | Impact / Cost |
|---|---|---|---|---|---|
| T1 | **Rounded-polygon shape grammar** (points, inner radius, rounding) | m3-expressive | Five food-group shapes + meal glyphs, all from one `SoftShape(points:, innerRatio:, rounding:)` | Custom `Shape` | ★★★ / medium |
| T2 | **Arc-length-resampled morphing** | m3-expressive | The primary button changes shape by time of day; shapes morph when a food is categorized | `Animatable` path with sampled points | ★★★ / medium |
| T3 | **Noise-breathing outline** (bezier handles perturbed by slow noise) | Candillon/Headspace | The "plate" and the character breathe gently at rest | `TimelineView` + `Canvas` | ★★★ / low |
| T4 | **Out-of-phase layered hills** (4.1 s / 4.0 s / 3.8 s loops) | Candillon/Headspace | Time-of-day ambient background on Today | `TimelineView` + paths | ★★ / low |
| T5 | **Spatial springs overshoot; color springs don't** | m3-expressive tokens | Global motion rule | `.spring(response:dampingFraction:)` vs `.easeOut` | ★★★ / free |
| T6 | **Slab press** (same-hue darker slab, face presses down) | Candillon/Duolingo | Primary actions and food chips | Two layers + offset on press | ★★ / low |
| T7 | **Color spreads from the touch point** | Candillon/Reflectly | Picking a meal slot tints the logging sheet | Masked growing circle | ★★ / low |
| T8 | **Background interpolates while you swipe between items** | Candillon/Philz | Swiping through meals and days in Diary | `interpolate` colors on scroll offset | ★★ / low |
| T9 | **Wavy fill that calms when complete** | m3-expressive | Food-group progress in Insights; amplitude → 0 when the day's group is met | `Canvas` sine path | ★★★ / low |
| T10 | **Gooey liquid transition** (blur peak + alpha threshold) | Skia LiquidPopup | The add button melts into the logging sheet | `Canvas` with `.blur` + `alphaThreshold` (iOS 17 `GraphicsContext` filters) | ★★★ / medium |
| T11 | **Staggered entry** (50 ms) | animate-react-native | Home content, food results, the celebration | `.transition` + per-index delay | ★★ / free |
| T12 | **Layout-spring disclosure** | animate-react-native | Expanding portion details without jumping | `withAnimation(.spring)` on layout | ★★ / free |
| T13 | **One path, infinite expressions** (interpolated mouth) | Candillon feedback | The character's mouth: content to delighted, **never sad** | Animatable `Shape` | ★★ / low |
| T14 | **Tabular counting numbers** | nourish | Every number in Insights | `.monospacedDigit()` + `.contentTransition(.numericText())` | ★ / free |
| T15 | **Glow = blurred halo + crisp core**; seeded confetti; reduced-motion fallbacks | AmbientKit | The celebration burst after logging (seeded per meal = the same meal always gets its own burst) | `Canvas` | ★★ / low |
| T16 | **Typed theme, no raw values in views** | Restyle | `Theme` with semantic tokens | Swift enums/structs | ★★ / free |
| T17 | **Completion moment + practice calendar** | heylinda (idea only) | After a meal: a full-color moment. In Diary: a calendar of daily plate compositions. | — | ★★★ / low |
| T18 | **Collection arc + no-guilt pause** | Waterllama, Finch | Monthly shape collections; rest days that never break anything | — | ★★★ / medium |
| T19 | **Ranges, not targets** | Gentler Streak | Calories shown as a soft "usual range" band, not a red line | — | ★★★ / low |

---

## 5. Proposed creative direction (summary; full spec in DESIGN.md)

**"Every meal is a shape. Every day is a still life."**

- Each of the five MyPlate food groups has its own **soft shape**, drawn from one shape grammar (T1), and its own color from your palette. Shape and color are redundant, so the system works for color-blind users and is recognizable without the name.
- Logging a food **drops its shapes onto today's plate** with velocity springs (T5) and a light haptic per shape. Over the day the plate becomes a unique composition: *your day's still life*. No photo needed; with a photo, the photo is clipped into a soft shape at the center.
- The plate **breathes** (T3) and the background drifts with the time of day (T4). The one primary button **morphs by meal** (T2) and **melts into logging** (T10).
- A small abstract companion, **Pip** (two dots and a mouth, built from the same shapes), reacts to meals with delight and is never disappointed (T13).
- Insights ("The science behind your plate") uses **wavy fills that calm when met** (T9), **ranges instead of targets** (T19), and a **calendar of still lifes** (T17).
- Long arc: each month's plates form a **gallery**. Rest days are built in (T18). No mandatory streaks.

Anti-patterns confirmed by the research: macro dashboards (nourish), dark neon ambience (AmbientKit), stock saturated colors (AuraMood), punishment states, and drawn food.

---

### Sources

- Repositories: [m3-expressive](https://github.com/ShinChven/m3-expressive) · [animate-react-native](https://github.com/animate-react-native) · [can-it-be-done-in-react-native](https://github.com/wcandillon/can-it-be-done-in-react-native) · [heylinda-app](https://github.com/heylinda/heylinda-app) · [React-Native-Animation-with-skia](https://github.com/elsahib/React-Native-Animation-with-skia) · [nourish](https://github.com/weihang369/nourish) · [AuraMood](https://github.com/greyscriptdg/AuraMood) · [AmbientKit](https://github.com/Axdliu/AmbientKit) · [restyle](https://github.com/shopify/restyle)
- Headspace: [Print: Headspace's fresh identity](https://www.printmag.com/?p=767405) · [Design Compass: Headspace rebranding](https://designcompass.org/en/2024/04/30/headspace/) · [Standards: Headspace guidelines](https://standards.site/examples/headspace) · [DixonBaxi case study](https://dixonbaxi.com/case-study/headspace) · [It's Nice That: Italic Studio × Headspace](https://www.itsnicethat.com/articles/italic-studio-headspace-graphic-design-project-250424) *(could not be fetched from this environment)*
- Waterllama: [App Store listing](https://apps.apple.com/app/id1454778585)
- Finch: [Deconstructor of Fun: widgets and retention](https://www.deconstructoroffun.com/blog/x0hd2ssr80y5n7gv0w967pg7hwd7tl) · [Appbot: Finch reviews](https://appbot.co/blog/finch-app-reviews-emotional-attachment-user-retention-product-loyalty/) · [Slate review](https://slate.com/technology/2026/09/finch-app-self-care-wellness-review.html) · [ScreensDesign showcase](https://screensdesign.com/showcase/finch-self-care-pet)
- Stoic: [MobileSyrup review](https://mobilesyrup.com/2019/06/09/stoic-self-reflection-journaling-app-review/) · [App Store listing](https://apps.apple.com/US/app/id1312926037)
- Duolingo: [Creative Bloq: Feather Bold](https://www.creativebloq.com/news/feather-bold) · [Design Week: Duolingo rebrand](https://www.designweek.co.uk/duolingo-rebrand-avoids-silicon-valley-tropes-and-reflects-companys-quirky-personality/) · [Johnson Banks](https://www.johnsonbanks.co.uk/templates/work/duolingo) · [Canny brand breakdown](https://www.canny-creative.com/brand-breakdown/brand/duolingo/)
- Gentler Streak: [Apple Developer: Behind the Design](https://developer.apple.com/news/?id=3m0ht22s)
- Bears Gratitude: [Apple Developer: The good news bears](https://developer.apple.com/news/?id=i74v3f4r)
