#!/usr/bin/env python3
"""Builds Nouri/Resources/Data/foods.json from the Portion Size USDA FNDDS export.

Usage: python3 tools/build_food_db.py path/to/portionsummary/data/food-data.json

Keeps only what the app uses and shortens keys. Nutrient values stay per 100 g:
cal = kcal, fr/veg/dai = cup-equivalents, gr/pro = ounce-equivalents,
sf = saturated fat g, from USDA FNDDS (tools/fndds_satfat.json, built by tools/fndds_satfat.py).
     The source's "fat" field is FPED *solid fats*, not saturated fat (olive oil = 0, butter = 81 g).
     For the ~100 regional foods not in FNDDS (codes 96xxxxxx), saturated fat is estimated as
     solid fats x the median saturated/solid ratio of matched foods in the same category.
tf = total fat g (FNDDS), shown in the meal nutrition breakdown.
as = added sugar g (the source's "sugar" field: FPED added sugars, 4.2 g per teaspoon).
"""
import json, re, sys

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

src = json.load(open(sys.argv[1]))
fndds = json.load(open("tools/fndds_satfat.json"))

# Median saturated / solid-fat ratio per category, for foods FNDDS doesn't cover.
ratios = {}
for f in src:
    hit, solid = fndds.get(str(f["fdc_id"])), float((f.get("macros") or {}).get("fat") or 0)
    if hit and solid > 0.5:
        ratios.setdefault(f.get("category", ""), []).append(min(1.0, hit["sat"] / solid))
median = {c: sorted(v)[len(v) // 2] for c, v in ratios.items()}
estimated = 0
out = []
for f in src:
    m = f.get("macros", {})
    portions = []
    seen = set()
    for p in f.get("portions", []):
        d = (p.get("description") or "").strip()
        g = p.get("gram_weight")
        if not d or not g or g <= 0:
            continue
        if d.lower() == "quantity not specified":
            d = "Typical serving"
        # One decimal is plenty for normal servings, but tiny ones (a saccharin tablet is 0.065 g)
        # would round to 0 and log nothing, so keep three decimals below 0.1 g (#28).
        grams = round(g, 1) if g >= 0.1 else round(g, 3)
        if grams <= 0:
            continue
        key = (d.lower(), grams)
        if key in seen:
            continue
        seen.add(key)
        portions.append([d, grams])
    def r(x, n=3):
        return round(float(x or 0), n)
    hit = fndds.get(str(f["fdc_id"]))
    if hit:
        sat, total = hit["sat"], hit["total"]
    else:
        solid = float(m.get("fat") or 0)
        sat, total = solid * median.get(f.get("category", ""), 0.5), solid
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
        "cal": r(m.get("calories"), 1),
        "fr": r(m.get("fruit")), "veg": r(m.get("vegetable")), "gr": r(m.get("grain")),
        "pro": r(m.get("protein")), "dai": r(m.get("dairy")),
        "sf": r(sat, 2), "tf": r(total, 2), "as": r(m.get("sugar"), 2),
        "po": portions,
    })
# Every serving must weigh something, or logging it adds nothing (#28).
import math
for food in out:
    for label, grams in food.get("po", []):
        assert isinstance(grams, (int, float)) and math.isfinite(grams) and grams > 0, (food["id"], label, grams)
json.dump(out, open("Nouri/Resources/Data/foods.json", "w"), separators=(",", ":"), ensure_ascii=False)
print(len(out), "foods;", estimated, "with estimated saturated fat")
