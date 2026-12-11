# Nouri JSON export (schema version 4)

Me → Your data → "Export everything (JSON)" writes one file. It is made on the phone and only leaves it if you share it.

```jsonc
{
  "app": "Nouri",
  "schemaVersion": 4,
  "exportedAt": "2026-12-07T10:00:00Z",       // ISO 8601
  "excluded": ["usage log", "settings password"],
  "profile": { ... },                          // every Profile field, as stored
  "meals": [
    {
      "date": "2026-12-07",                    // calendar date the meal belongs to (time-zone independent)
      "meal": "breakfast",                     // breakfast, morningSnack, lunch, afternoonSnack, dinner, eveningSnack
      "loggedAt": "2026-12-07T08:12:00Z",
      "method": "photoTag",                    // search, photoTag, photoOnly, memory, recent, usual, skipped
      "skipped": false,                        // "didn't eat"
      "note": "Sunday pancakes",
      "itemCount": 0,                          // photo-only meals: items in the picture
      "photoJPEG": "<base64>",                 // null when no photo
      "leftoverPhotoJPEG": null,
      "foods": [
        {
          "foodID": 53204000, "name": "Pancakes, plain",
          "portion": "1 medium pancake", "gramsPerUnit": 38, "quantity": 2,
          "eatenFraction": 1, "grams": 76,
          "addedAt": "2026-12-07T08:12:00Z",
          "tag": { "x": 0.42, "y": 0.55 },     // position on photoJPEG, 0–1; null when not tagged
          "per100g": { ... },                  // nutrition snapshot per 100 g
          "nutrients": { ... }                 // for the amount eaten
        }
      ]
    }
  ],
  "water": [                                   // each "I had water"
    { "date": "2026-12-07", "at": "2026-12-07T10:05:00Z" },
    { "date": "2026-12-07", "at": "2026-12-07T13:40:00Z", "milliliters": 250 }   // only when an amount was chosen
  ],
  "favorites": [                               // saved meals and recipes
    { "name": "Fried rice", "pinned": true, "servings": 4, "createdAt": "…",
      "ingredients": [ { "foodID": 56205000, "name": "Rice, white, cooked", "portion": "1 cup",
                         "gramsPerUnit": 158, "quantity": 4, "per100g": { ... } } ] }
  ],
  "myFoods": [                                 // foods added from a label; amounts per serving
    { "foodID": -48213, "name": "Ube bar", "group": "grains", "servingLabel": "1 bar", "servingGrams": 40,
      "groupAmount": 1, "calories": 180, "saturatedFat": 2, "addedSugar": 8, "createdAt": "…" }
  ]
}
```

Not included: the on-device usage log (it holds no meal content) and the settings password.

## Restoring

Me → Your data → "Restore from a backup…" reads versions 1–4 and refuses newer ones. Nothing on the phone changes until
the person taps Restore.

1. **Check.** Each record is validated: a real calendar date in a sensible year, a known meal, finite amounts in range,
   tags inside the photo, and photos that decode. A bad record is counted and left out; it never stops the rest.
   Version 1 meals carry `day` as a moment instead of `date`; those days are read in the phone's time zone, and the
   preview says so.
2. **Preview.** The same comparison the restore uses: new meals and foods, water, favorites and My foods to add,
   what's already here, records left out, same-name records kept both ways, and photo pins left off.
3. **Restore.** One save. If it fails, everything is rolled back and the profile is untouched. A replace needs meals or
   water in the file, so an empty or unreadable backup can never erase the diary.

Matching, so restoring the same file twice changes nothing:
- Meals by calendar date and slot. Blank fields are filled; nothing on the phone is overwritten.
- Foods by food ID, portion, amount and time (to the second). Each food here matches one in the file, so two
  identical servings stay two.
- Water by calendar date, time (to the second) and amount, one-for-one. The exported `date` wins over the moment.
- Favorites by name and contents (servings and ingredients). A different favorite with the same name is added as
  "Name (from backup)".
- My foods by name and contents. A different food with the same name is added as "Name (from backup)". If its ID
  already means another food here, it gets a new ID, and restored meals and favorites follow it; logged foods keep
  their name and nutrition snapshot either way.
- Photo pins come only with the photo they were placed on. If the meal here keeps a different photo, the pins are left
  off and the preview says how many.

The profile is restored only if chosen, and only after the diary saves. The settings password is never in a file.

Version 3 had no `favorites` or `myFoods`. Version 2 had no `water` list. Version 1 (before December 2026) had only date, meal, loggedAt and foods.
