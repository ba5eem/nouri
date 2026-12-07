#!/usr/bin/env python3
"""Builds Nouri/Resources/Data/foods.json from the Portion Size USDA FNDDS export.

Usage: python3 tools/build_food_db.py path/to/portionsummary/data/food-data.json

Keeps only what the app uses and shortens keys. Nutrient values stay per 100 g:
cal = kcal, fr/veg/dai = cup-equivalents, gr/pro = ounce-equivalents,
sf = saturated fat g (the source's "fat" field, as used by Portion Size),
as = added sugar g (the source's "sugar" field).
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
        key = (d.lower(), round(g, 1))
        if key in seen:
            continue
        seen.add(key)
        portions.append([d, round(g, 1)])
    def r(x, n=3):
        return round(float(x or 0), n)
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
        "sf": r(m.get("fat"), 2), "as": r(m.get("sugar"), 2),
        "po": portions,
    })
json.dump(out, open("Nouri/Resources/Data/foods.json", "w"), separators=(",", ":"), ensure_ascii=False)
print(len(out), "foods")
