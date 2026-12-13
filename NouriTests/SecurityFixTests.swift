import XCTest
import SwiftData
import ImageIO
import UIKit
@testable import Nouri

private let pear = Food(id: 21, name: "Pear, raw", synonyms: [], category: "Fruit", foodType: "", sizeTemplate: "",
                        priority: 1, per100g: Nutrients(calories: 57, fruit: 0.8),
                        portions: [Portion(label: "1 medium", grams: 178)], simplifiedName: "pear")

/// Fixes from the security review (#144–#151) and the photo-only save (#139).
@MainActor
final class SecurityFixTests: XCTestCase {
    private var container: ModelContainer!
    private var context: ModelContext { container.mainContext }

    override func setUp() async throws {
        container = try NouriStore.makeContainer(inMemory: true)
    }

    private func entries(_ ctx: ModelContext? = nil) -> [MealEntry] {
        (try? (ctx ?? context).fetch(FetchDescriptor<MealEntry>())) ?? []
    }

    private func plan(_ ctx: ModelContext) throws -> DataImport.Plan {
        try DataImport.parse(try DataExport.makeData(entries: entries(ctx), profile: Profile()))
    }

    // MARK: #144

    func testWrongGuessesSurviveARelaunch() {
        let defaults = UserDefaults(suiteName: UUID().uuidString)!
        let storage = MemoryStorage()
        let store = ProfileStore(defaults: defaults, vault: PasswordVault(storage: storage))
        XCTAssertTrue(store.setPassword("garden"))
        store.isUnlocked = false
        let now = Date()
        for _ in 0..<6 { _ = store.attemptUnlock("wrong", now: now) }
        XCTAssertNotNil(store.retryAfter)

        let relaunched = ProfileStore(defaults: defaults, vault: PasswordVault(storage: storage))
        XCTAssertEqual(relaunched.failedAttempts, store.failedAttempts)
        XCTAssertEqual(relaunched.retryAfter, store.retryAfter)
        if case .waitUntil = relaunched.attemptUnlock("garden", now: now) {} else {
            XCTFail("quitting Nouri must not skip the wait")
        }
    }

    func testAClockSetBackCannotStretchTheWait() {
        let defaults = UserDefaults(suiteName: UUID().uuidString)!
        let now = Date()
        defaults.set(now.addingTimeInterval(86_400 * 365), forKey: "nouri.settingsLock.retryAfter")
        let store = ProfileStore(defaults: defaults, vault: PasswordVault(storage: MemoryStorage()))
        guard case .waitUntil(let until) = store.attemptUnlock("x", now: now) else { return XCTFail() }
        XCTAssertLessThanOrEqual(until, now.addingTimeInterval(900))
    }

    // MARK: #145

    func testAnUnreadableKeychainKeepsSettingsLocked() {
        XCTAssertTrue(PasswordVault(storage: UnavailableStorage()).hasPassword)
        XCTAssertFalse(PasswordVault(storage: MemoryStorage()).hasPassword)
        let defaults = UserDefaults(suiteName: UUID().uuidString)!
        XCTAssertTrue(ProfileStore(defaults: defaults, vault: PasswordVault(storage: MemoryStorage())).setPassword("garden"))
        let store = ProfileStore(defaults: defaults, vault: PasswordVault(storage: UnavailableStorage()))
        XCTAssertTrue(store.isLocked, "a password was set, and the Keychain can't be read: stay locked")
        store.refreshPasswordState()
        XCTAssertTrue(store.isLocked)
    }

    func testAKeychainErrorNeverLocksSettingsThatWereNeverLocked() {
        let store = ProfileStore(defaults: UserDefaults(suiteName: UUID().uuidString)!,
                                 vault: PasswordVault(storage: UnavailableStorage()))
        XCTAssertFalse(store.isLocked)
    }

    // MARK: #146, #147

    func testHugeYearsAndFoodIDsAreRefusedWithoutACrash() {
        XCTAssertNil(DataImport.key(for: "922337203685477-12-31"))
        XCTAssertNil(DataImport.key(for: "0-01-01"))
        XCTAssertFalse(DataImport.personalFoodIDs.contains(Int.min))
        let id = DataImport.freshID(after: [DataImport.personalFoodIDs.lowerBound, -1])
        XCTAssertTrue(DataImport.personalFoodIDs.contains(id))
        XCTAssertEqual(DataImport.freshID(after: []), -1)
        XCTAssertEqual(DataImport.freshID(after: [-1, -5]), -6)
    }

    // MARK: #148

    func testAFileWithTooManyRecordsIsRefused() {
        let meals = Array(repeating: "{}", count: DataImport.Limits.meals + 1).joined(separator: ",")
        let json = Data(#"{"app":"Nouri","schemaVersion":1,"meals":[\#(meals)]}"#.utf8)
        XCTAssertThrowsError(try DataImport.parse(json)) { error in
            XCTAssertEqual(error as? DataImport.ImportError, .tooLarge)
        }
    }

    // MARK: #149, #151

    private func bigJPEG(width: Int, height: Int) -> Data {
        let space = CGColorSpaceCreateDeviceRGB()
        let ctx = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                            bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
        ctx.setFillColor(UIColor.green.cgColor)
        ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))
        let out = NSMutableData()
        let dest = CGImageDestinationCreateWithData(out, "public.jpeg" as CFString, 1, nil)!
        CGImageDestinationAddImage(dest, ctx.makeImage()!, nil)
        XCTAssertTrue(CGImageDestinationFinalize(dest))
        return out as Data
    }

    private func longestSide(_ data: Data) -> Int {
        let source = CGImageSourceCreateWithData(data as CFData, nil)!
        let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as! [CFString: Any]
        return max(props[kCGImagePropertyPixelWidth] as! Int, props[kCGImagePropertyPixelHeight] as! Int)
    }

    func testRestoredPhotosMustBeImagesOfASensibleSize() {
        XCTAssertNil(DataImport.checkedPhoto(Data("not a photo".utf8)))
        XCTAssertEqual(DataImport.checkedPhoto(TestPhoto.red), TestPhoto.red, "Nouri's own photos stay byte for byte")
        let big = bigJPEG(width: 3_000, height: 400)
        let checked = DataImport.checkedPhoto(big)
        XCTAssertNotNil(checked)
        XCTAssertEqual(longestSide(checked!), 1_024)
    }

    func testLibraryPhotosAreDecodedSmall() throws {
        let image = try XCTUnwrap(UIImage.downsampled(from: bigJPEG(width: 4_000, height: 300)))
        XCTAssertLessThanOrEqual(max(image.size.width, image.size.height) * image.scale, 2_048)
        XCTAssertNil(UIImage.downsampled(from: Data("nope".utf8)))
    }

    // MARK: #142

    func testRestoreBringsBackAMissingPinOnTheSamePhoto() throws {
        let source = try NouriStore.makeContainer(inMemory: true)
        var tagged = DraftFood(food: pear, portion: pear.portions[0])
        tagged.tag = CGPoint(x: 0.6, y: 0.4)
        MealLog.log([tagged], meal: .dinner, day: .now, photo: TestPhoto.red, method: "photoTag", context: source.mainContext)
        let withPin = try plan(source.mainContext)
        let food = try XCTUnwrap(entries(source.mainContext).first?.foods.first)
        food.tagX = -1
        food.tagY = -1
        try source.mainContext.save()
        let withoutPin = try plan(source.mainContext)

        _ = try XCTUnwrap(DataImport.apply(withoutPin, replace: false, restoreProfile: false, context: context))
        XCTAssertNil(entries().first?.foods.first?.tag)
        XCTAssertEqual(DataImport.preview(withPin, replace: false, context: context).pinsAdded, 1)
        let result = try XCTUnwrap(DataImport.apply(withPin, replace: false, restoreProfile: false, context: context))
        XCTAssertEqual(result.pinsAdded, 1)
        XCTAssertEqual(result.foodsAdded, 0)
        XCTAssertEqual(entries().first?.foods.count, 1)
        XCTAssertEqual(entries().first?.foods.first?.tag, CGPoint(x: 0.6, y: 0.4))
        let again = try XCTUnwrap(DataImport.apply(withPin, replace: false, restoreProfile: false, context: context))
        XCTAssertEqual(again.pinsAdded, 0, "restoring twice adds nothing")
        withExtendedLifetime(source) {}
    }

    // MARK: #139

    func testPhotoOnlyKeepsTheMealsNoteCountAndMethod() throws {
        MealLog.log([DraftFood(food: pear, portion: pear.portions[0])], meal: .lunch, day: .now, photo: nil,
                    note: "With friends", method: "search", context: context)
        let lunch = try XCTUnwrap(entries().first)
        XCTAssertTrue(MealLog.logPhotoOnly(photo: TestPhoto.blue, note: "  ", itemCount: 9, meal: .lunch, day: .now,
                                           context: context))
        XCTAssertEqual(lunch.note, "With friends")
        XCTAssertEqual(lunch.itemCount, 9, "a meal with no count yet takes the photo's")
        XCTAssertEqual(lunch.method, "search")
        XCTAssertTrue(MealLog.logPhotoOnly(photo: TestPhoto.blue, note: "Seconds", itemCount: 2, meal: .lunch, day: .now,
                                           context: context))
        XCTAssertEqual(lunch.note, "With friends\nSeconds")
        XCTAssertEqual(lunch.itemCount, 9, "a count already set stays")
        XCTAssertEqual(lunch.foods.count, 1)
    }
}
