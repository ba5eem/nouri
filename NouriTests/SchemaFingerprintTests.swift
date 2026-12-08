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

    func testCurrentModelsMatchSchemaV1() {
        let schema = Schema(versionedSchema: NouriSchemaV1.self)
        var actual: [String: Set<String>] = [:]
        for entity in schema.entities {
            actual[entity.name] = Set(entity.properties.map(\.name))
        }
        XCTAssertEqual(actual, expectedV1)
    }

    func testMigrationPlanEndsAtCurrentVersion() {
        XCTAssertEqual(NouriMigrationPlan.schemas.last?.versionIdentifier, NouriSchemaV1.versionIdentifier)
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
        let schema = Schema(versionedSchema: NouriSchemaV1.self)
        let reopened = try ModelContainer(for: schema, migrationPlan: NouriMigrationPlan.self,
                                          configurations: ModelConfiguration(schema: schema, url: url))
        let entries = try reopened.mainContext.fetch(FetchDescriptor<MealEntry>())
        XCTAssertEqual(entries.map(\.note), ["kept"])
    }
}
