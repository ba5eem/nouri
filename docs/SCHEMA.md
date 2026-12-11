# Stored data and schema versions

Nouri stores meals with SwiftData. The schema is versioned (`Nouri/Model/Schema.swift`) so a diary written by any
released version always opens in a later one. `DataStore` shows a retry screen instead of crashing if a store can't
be opened, and it never deletes the store.

| Version | Since | Change |
|---|---|---|
| 1.0.0 | December 2026 | First versioned schema. `MealEntry`, `LoggedFood`, `UsageEvent`, including `MealEntry.dayKey`. |
| 3.0.0 | December 2026 | Adds `FavoriteMeal`, `FavoriteFood` (#71) and `PersonalFood` (#72). Lightweight stage from 2.0.0. |
| 2.0.0 | December 2026 | Adds `WaterSip` (id, at, dayKey, milliliters; issue #49). Lightweight stage from 1.0.0. The other models didn't change, so both versions list the same classes. |

## Changing a stored property

Any change to an `@Model` class's stored properties (add, remove, rename, change type) needs a new version.
`SchemaFingerprintTests` fails until you do it.

When a version only *adds* a model, the unchanged classes can stay shared between versions (as in 2.0.0).

1. **Freeze the old version.** Copy the current model classes, unchanged, into `NouriSchemaV1` as nested types
   (`extension NouriSchemaV1 { @Model final class MealEntry { … } }`) and list those nested types in its `models`.
2. **Add `NouriSchemaV2`** listing the top-level (changed) models, with `Schema.Version(2, 0, 0)`.
3. **Add a stage** to `NouriMigrationPlan.stages`:
   - `.lightweight(fromVersion: NouriSchemaV1.self, toVersion: NouriSchemaV2.self)` for additive changes
     (a new property with a default value, a new model);
   - `.custom(...)` with `willMigrate`/`didMigrate` when values must be transformed.
   Append V2 to `schemas` and point `NouriStore.schema` at V2.
4. **Update `SchemaFingerprintTests`** with the V2 property list, and add a test that writes a store with the V1 types
   and opens it with the plan.
5. **Test on a phone with real data** before release: install the App Store/TestFlight build, log meals,
   then install the new build over it.

Keep migrations additive where possible. Never delete a user's store to recover from a failed migration.
