"""Saturated fat for every food, from the USDA FNDDS nutrient value tables (nutrient 606).

Usage (needs openpyxl):
  python3 tools/fndds_satfat.py path/to/food-data.json "2017-2018 FNDDS At A Glance - FNDDS Nutrient Values.xlsx" ...

The tables are downloaded from USDA ARS, Food Surveys Research Group ("FNDDS Download Databases").
Each food is matched by food code; when several releases have the code, the one whose energy matches
the Portion Size record wins. Writes tools/fndds_satfat.json: {fdc_id: {"sat": g, "total": g}} per 100 g.
"""
import json, sys, openpyxl
tables = {}
for path in sys.argv[2:]:
    ws = openpyxl.load_workbook(path, read_only=True).worksheets[0]
    rows = ws.iter_rows(values_only=True)
    next(rows); header = [str(h or '').replace('\n', ' ') for h in next(rows)]
    ci = {k: header.index(next(h for h in header if h.startswith(k))) for k in ['Food code', 'Main food description', 'Energy', 'Total Fat', 'Fatty acids, total saturated']}
    t = {}
    for r in rows:
        if r[0] is None: continue
        t[str(r[ci['Food code']])] = (float(r[ci['Energy']] or 0), float(r[ci['Total Fat']] or 0), float(r[ci['Fatty acids, total saturated']] or 0), r[ci['Main food description']])
    tables[path] = t
src = json.load(open(sys.argv[1]))
out, stats = {}, {'matched': 0, 'missing': 0, 'kcal_mismatch': 0}
for f in src:
    code = str(f.get('code')); kcal = float((f.get('macros') or {}).get('calories') or 0)
    cands = [t[code] for t in tables.values() if code in t]
    if not cands: stats['missing'] += 1; continue
    best = min(cands, key=lambda c: abs(c[0] - kcal))
    if abs(best[0] - kcal) > 2: stats['kcal_mismatch'] += 1
    out[str(f['fdc_id'])] = {'sat': round(best[2], 2), 'total': round(best[1], 2)}
    stats['matched'] += 1
json.dump(out, open('tools/fndds_satfat.json', 'w'), separators=(',', ':'), sort_keys=True)
print(stats)
by = {str(f['fdc_id']): f for f in src}
for name in ['Butter, stick', 'Milk, whole', 'Olive oil', 'Banana, raw', 'Cheddar cheese', 'Beef steak, broiled']:
    f = next((x for x in src if x['name'].lower().startswith(name.lower())), None)
    if f: print(f['name'], '| source fat', f['macros'].get('fat'), '| FNDDS', out.get(str(f['fdc_id'])))
