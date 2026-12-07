import XCTest
@testable import Nouri

final class FoodDatabaseTests: XCTestCase {
    @MainActor
    func testLoadCanRecoverFromMissingAndInvalidCatalogs() async throws {
        let database = FoodDatabase()
        await database.load(from: nil)
        XCTAssertFalse(database.isLoaded)
        XCTAssertNotNil(database.loadError)

        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString).appendingPathExtension("json")
        defer { try? FileManager.default.removeItem(at: url) }
        try Data("invalid JSON".utf8).write(to: url)
        await database.load(from: url)
        XCTAssertFalse(database.isLoaded)
        XCTAssertNotNil(database.loadError)

        try Data(#"[{"id":1,"n":"Banana"}]"#.utf8).write(to: url)
        await database.load(from: url)
        XCTAssertTrue(database.isLoaded)
        XCTAssertNil(database.loadError)
        XCTAssertEqual(database.search("banana").first?.id, 1)
    }
}
