# Nouri JSON export (schema version 3)

Me → Your data → "Export everything (JSON)" writes one file. It is made on the phone and only leaves it if you share it.

```jsonc
{
  "app": "Nouri",
  "schemaVersion": 3,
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
  ]
}
```

Not included: the on-device usage log (it holds no meal content) and the settings password.

Version 2 had no `water` list. Version 1 (before December 2026) had only date, meal, loggedAt and foods.
