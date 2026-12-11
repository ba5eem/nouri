import XCTest
import SwiftData
@testable import Nouri

/// Guards the stored data layout. If this fails, a model's stored properties changed: add a new schema version
/// and migration stage (docs/SCHEMA.md), then update the expected list here for the new version.
final class SchemaFingerprintTests: XCTestCase {
    private let expectedV1: [String: Set<String>] = [
        "MealEntry": ["id", "day", "dayKey", "mealRaw", "loggedAt", "photo", "note", "itemCount", "skipped",
                      "leftoverPhoto", "method", "foods"],
        "LoggedFood": ["id", "foodID", "name", "portionLabel", "gramsPerUnit", "quantity", "eatenFraction",
                       "per100g", "addedAt", "tagX", "tagY", "entry"],
        "UsageEvent": ["date", "name", "detail"]
    ]

    private var expectedV2: [String: Set<String>] {
        expectedV1.merging(["WaterSip": ["id", "at", "dayKey", "milliliters"]]) { a, _ in a }
    }

    private var expectedV3: [String: Set<String>] {
        expectedV2.merging([
            "FavoriteMeal": ["id", "name", "pinned", "servings", "createdAt", "lastUsedAt", "foods"],
            "FavoriteFood": ["foodID", "name", "portionLabel", "gramsPerUnit", "quantity", "per100g", "order", "favorite"],
            "PersonalFood": ["id", "foodID", "name", "groupRaw", "servingLabel", "servingGrams", "groupAmount", "calories",
                             "saturatedFat", "addedSugar", "createdAt"]
        ]) { a, _ in a }
    }

    func testCurrentModelsMatchSchemaV3() {
        let schema = Schema(versionedSchema: NouriSchemaV3.self)
        var actual: [String: Set<String>] = [:]
        for entity in schema.entities {
            actual[entity.name] = Set(entity.properties.map(\.name))
        }
        XCTAssertEqual(actual, expectedV3)
    }

    func testCurrentModelsMatchSchemaV2() {
        let schema = Schema(versionedSchema: NouriSchemaV2.self)
        var actual: [String: Set<String>] = [:]
        for entity in schema.entities {
            actual[entity.name] = Set(entity.properties.map(\.name))
        }
        XCTAssertEqual(actual, expectedV2)
    }

    func testCurrentModelsMatchSchemaV1() {
        let schema = Schema(versionedSchema: NouriSchemaV1.self)
        var actual: [String: Set<String>] = [:]
        for entity in schema.entities {
            actual[entity.name] = Set(entity.properties.map(\.name))
        }
        XCTAssertEqual(actual, expectedV1)
    }

    func testMigrationPlanEndsAtCurrentVersion() {
        XCTAssertEqual(NouriMigrationPlan.schemas.last?.versionIdentifier, NouriSchemaV3.versionIdentifier)
        XCTAssertEqual(NouriStore.schema.entities.count, NouriSchemaV3.models.count)
    }

    @MainActor
    func testStoreOpensWithMigrationPlan() throws {
        let container = try NouriStore.makeContainer(inMemory: true)
        let entry = MealEntry(day: .now, meal: .lunch)
        container.mainContext.insert(entry)
        XCTAssertNoThrow(try container.mainContext.save())
    }

    /// An existing store on disk, created without the versioned schema (as by earlier builds), opens with it.
    @MainActor
    func testUnversionedStoreOnDiskOpensWithPlan() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).store")
        defer {
            for suffix in ["", "-shm", "-wal"] { try? FileManager.default.removeItem(atPath: url.path + suffix) }
        }
        do {
            let legacy = try ModelContainer(for: MealEntry.self, LoggedFood.self, UsageEvent.self,
                                            configurations: ModelConfiguration(url: url))
            let entry = MealEntry(day: .now, meal: .dinner)
            entry.note = "kept"
            legacy.mainContext.insert(entry)
            try legacy.mainContext.save()
        }
        let schema = NouriStore.schema
        let reopened = try ModelContainer(for: schema, migrationPlan: NouriMigrationPlan.self,
                                          configurations: ModelConfiguration(schema: schema, url: url))
        let entries = try reopened.mainContext.fetch(FetchDescriptor<MealEntry>())
        XCTAssertEqual(entries.map(\.note), ["kept"])
    }

    /// A version 2 store migrates to version 3: meals and water kept, favorites and personal foods can be added.
    @MainActor
    func testVersion2StoreMigratesToVersion3() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).store")
        defer {
            for suffix in ["", "-shm", "-wal"] { try? FileManager.default.removeItem(atPath: url.path + suffix) }
        }
        do {
            let v2 = Schema(versionedSchema: NouriSchemaV2.self)
            let old = try ModelContainer(for: v2, configurations: ModelConfiguration(schema: v2, url: url))
            let entry = MealEntry(day: .now, meal: .dinner)
            entry.note = "v2 meal"
            old.mainContext.insert(entry)
            old.mainContext.insert(WaterSip(milliliters: 250))
            try old.mainContext.save()
        }
        let schema = NouriStore.schema
        let reopened = try ModelContainer(for: schema, migrationPlan: NouriMigrationPlan.self,
                                          configurations: ModelConfiguration(schema: schema, url: url))
        let context = reopened.mainContext
        XCTAssertEqual(try context.fetch(FetchDescriptor<MealEntry>()).map(\.note), ["v2 meal"])
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<WaterSip>()), 1)
        context.insert(FavoriteMeal(name: "Toast"))
        context.insert(PersonalFood(foodID: -5000, name: "Oat bar"))
        XCTAssertNoThrow(try context.save())
    }

    /// A version 1 store (before water) migrates to version 2: meals kept, water can be added.
    @MainActor
    func testVersion1StoreMigratesToVersion2() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).store")
        defer {
            for suffix in ["", "-shm", "-wal"] { try? FileManager.default.removeItem(atPath: url.path + suffix) }
        }
        do {
            let v1 = Schema(versionedSchema: NouriSchemaV1.self)
            let old = try ModelContainer(for: v1, configurations: ModelConfiguration(schema: v1, url: url))
            let entry = MealEntry(day: .now, meal: .lunch)
            entry.note = "before water"
            old.mainContext.insert(entry)
            try old.mainContext.save()
        }
        let schema = NouriStore.schema
        let reopened = try ModelContainer(for: schema, migrationPlan: NouriMigrationPlan.self,
                                          configurations: ModelConfiguration(schema: schema, url: url))
        XCTAssertEqual(try reopened.mainContext.fetch(FetchDescriptor<MealEntry>()).map(\.note), ["before water"])
        reopened.mainContext.insert(WaterSip())
        XCTAssertNoThrow(try reopened.mainContext.save())
        XCTAssertEqual(try reopened.mainContext.fetchCount(FetchDescriptor<WaterSip>()), 1)
    }
}
