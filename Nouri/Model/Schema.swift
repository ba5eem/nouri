import Foundation
import SwiftData

/// Versioned storage schema.
///
/// Version 1 is the store as it exists on phones today (it includes `MealEntry.dayKey`). From here on, any change
/// to a stored property needs a new schema version and a migration stage, so older diaries always open.
/// `SchemaFingerprintTests` fails if a model changes without that step. How to add a version: docs/SCHEMA.md.
enum NouriSchemaV1: VersionedSchema {
    static var versionIdentifier: Schema.Version { Schema.Version(1, 0, 0) }
    static var models: [any PersistentModel.Type] { [MealEntry.self, LoggedFood.self, UsageEvent.self] }
}

/// Version 2 adds `WaterSip` (issue #49). The other models are unchanged, so both versions share their classes.
enum NouriSchemaV2: VersionedSchema {
    static var versionIdentifier: Schema.Version { Schema.Version(2, 0, 0) }
    static var models: [any PersistentModel.Type] { [MealEntry.self, LoggedFood.self, UsageEvent.self, WaterSip.self] }
}

/// Version 3 adds favorites and personal foods (#71, #72). Again only new models.
enum NouriSchemaV3: VersionedSchema {
    static var versionIdentifier: Schema.Version { Schema.Version(3, 0, 0) }
    static var models: [any PersistentModel.Type] {
        [MealEntry.self, LoggedFood.self, UsageEvent.self, WaterSip.self, FavoriteMeal.self, FavoriteFood.self, PersonalFood.self]
    }
}

enum NouriMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] { [NouriSchemaV1.self, NouriSchemaV2.self, NouriSchemaV3.self] }
    static var stages: [MigrationStage] {
        [.lightweight(fromVersion: NouriSchemaV1.self, toVersion: NouriSchemaV2.self),
         .lightweight(fromVersion: NouriSchemaV2.self, toVersion: NouriSchemaV3.self)]
    }
}

enum NouriStore {
    /// The current schema; the container is always opened with the migration plan.
    static var schema: Schema { Schema(versionedSchema: NouriSchemaV3.self) }

    static func makeContainer(inMemory: Bool = false) throws -> ModelContainer {
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: inMemory)
        return try ModelContainer(for: schema, migrationPlan: NouriMigrationPlan.self, configurations: configuration)
    }
}
