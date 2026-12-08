#!/usr/bin/env python3
"""Builds Nouri/Resources/Data/foods.json from the food data set (version 3).

Usage: python3 tools/build_food_db.py [data/food-data-v3.json]

Version 3 is the Portion Size USDA FNDDS export with nutrition re-checked against the USDA source
files: each food has `nutrition_per_100g` (FPED food-group equivalents, added sugars, and FNDDS
saturated fat, total fat, protein, carbohydrate, fibre, sugars) and a `source` record of how it matched.

Keeps only what the app uses and shortens keys. Values stay per 100 g:
cal = kcal, fr/veg/dai = cup-equivalents, gr/pro = ounce-equivalents,
sf = saturated fat g (FNDDS). For the ~100 regional foods with no FNDDS code (96xxxxxx), the data set
     has no saturated fat; it is estimated as the legacy solid-fat value x the median saturated/solid
     ratio of matched foods in the same category, as before.
as = added sugar g (FPED added sugars).
Foods with no verified nutrition at all are left out (2 in version 3) and listed when building.
"""
import json, math, re, sys

# Same clean-up as Portion Size's formatDisplayName (utils/perform-search.js).
PATTERNS = [
    (r"baked, broiled, or roasted", "cooked"), (r"broiled or roasted", "roasted"),
    (r"baked or broiled", "broiled"), (r"baked or roasted", "baked"),
    (r", NS as to part and cooking method", ""), (r", NS as to cooking method", ""),
    (r", NS as to part", ""), (r", NS as to skin eaten", ", (NS skin)"), (r"^NS as to skin eaten", "(NS skin)"),
]

def display_name(name):
    for find, rep in PATTERNS:
        name = re.sub(find, rep, name, flags=re.I)
    name = name.strip()
    name = re.sub(r"\s*,\s*", ", ", name)
    name = re.sub(r",\s*$", "", name)
    name = re.sub(r"^\s*,", "", name)
    name = re.sub(r"\s{2,}", " ", name)
    name = re.sub(r"\(\s+", "(", name)
    name = re.sub(r"\s+\)", ")", name)
    name = re.sub(r",\s*\(", " (", name)
    return name

src = json.load(open(sys.argv[1] if len(sys.argv) > 1 else "data/food-data-v3.json"))

def nutrition(f):
    return f.get("nutrition_per_100g") or {}

def legacy_solid_fat(f):
    return float((f.get("source") or {}).get("legacy_fat_value_unverified_g") or 0)

# Median saturated / legacy solid-fat ratio per category, for foods FNDDS doesn't cover.
ratios = {}
for f in src:
    sat, solid = nutrition(f).get("saturated_fat_g"), legacy_solid_fat(f)
    if sat is not None and solid > 0.5:
        ratios.setdefault(f.get("category", ""), []).append(min(1.0, sat / solid))
median = {c: sorted(v)[len(v) // 2] for c, v in ratios.items()}
estimated, skipped = 0, []
out = []
for f in src:
    m = nutrition(f)
    if m.get("energy_kcal") is None:
        skipped.append(f'{f["fdc_id"]} {f["name"]} ({(f.get("source") or {}).get("nutrition_status")})')
        continue
    portions = []
    seen = set()
    for p in f.get("portions", []):
        d = (p.get("description") or "").strip()
        g = p.get("gram_weight")
        if not d or not g or not math.isfinite(g) or g <= 0:
            continue
        if d.lower() == "quantity not specified":
            d = "Typical serving"
        grams = round(g, 1) or g
        key = (d.lower(), grams)
        if key in seen:
            continue
        seen.add(key)
        portions.append([d, grams])
    def r(x, n=3):
        return round(float(x or 0), n)
    sat = m.get("saturated_fat_g")
    if sat is None:
        sat = legacy_solid_fat(f) * median.get(f.get("category", ""), 0.5)
        estimated += 1
    out.append({
        "id": f["fdc_id"],
        "n": display_name(f["name"]),
        "sn": (f.get("simplified_name") or "").strip(),
        # All synonyms: the tuned ranking gives exact synonym matches the top score.
        "s": sorted({s.strip().lower() for s in f.get("synonyms", []) if s and s.strip()}),
        "c": f.get("category", ""),
        "t": f.get("foodType", ""),
        "z": f.get("template", ""),
        "p": int(f.get("priority") or 0),
        "cal": r(m.get("energy_kcal"), 1),
        "fr": r(m.get("fruit_cup_eq")), "veg": r(m.get("vegetable_cup_eq")), "gr": r(m.get("grain_oz_eq")),
        "pro": r(m.get("protein_foods_oz_eq")), "dai": r(m.get("dairy_cup_eq")),
        "sf": r(sat, 2), "as": r(m.get("added_sugar_g"), 2),
        "po": portions,
    })
# Every serving must weigh something, or logging it adds nothing (#28).
for food in out:
    for label, grams in food.get("po", []):
        assert isinstance(grams, (int, float)) and math.isfinite(grams) and grams > 0, (food["id"], label, grams)
json.dump(out, open("Nouri/Resources/Data/foods.json", "w"), separators=(",", ":"), ensure_ascii=False)
print(len(out), "foods;", estimated, "with estimated saturated fat")
if skipped:
    print("Left out (no verified nutrition):", *skipped, sep="\n  ")
