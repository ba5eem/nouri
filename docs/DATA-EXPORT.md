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

Me → Your data → "Restore from a backup…" reads any version (1–4). It shows what's in the file, then adds it to the
phone or, if chosen, replaces the meals and water first. Meals, foods (same food, portion, amount and time) and water
already on the phone are skipped, so restoring the same file twice changes nothing. Favorites and My foods are merged
by name. The profile is restored only if chosen; the settings password is never in a file.

Version 3 had no `favorites` or `myFoods`. Version 2 had no `water` list. Version 1 (before December 2026) had only date, meal, loggedAt and foods.
