import Foundation
import SwiftData
import CoreGraphics
import ImageIO

/// Restores a Nouri JSON export (#70), in three steps:
/// 1. `parse` reads any supported export (versions 1–4) into a validated `Plan`. Nothing on the phone changes,
///    and records that can't be trusted (bad dates, impossible amounts, broken photos) are counted, not kept (#79).
/// 2. `compare` works out what's new, what's already here and what conflicts, without touching the phone (#80).
/// 3. `apply` makes exactly those changes in one save, then restores the profile only if that save worked.
/// The preview and the restore share one comparison, so what the preview says is what happens.
/// Adding a file twice changes nothing.
enum DataImport {
    static let supportedVersions = 1...DataExport.schemaVersion

    /// Limits that keep a huge or crafted file from exhausting memory or filling the store (#146).
    /// Far above a real diary: six meals a day for ten years is about 22,000 meals.
    enum Limits {
        static let fileBytes = 250 * 1024 * 1024
        static let meals = 40_000
        static let foodsPerMeal = 300
        static let water = 150_000
        static let favorites = 5_000
        static let myFoods = 10_000
        /// A restored photo larger than this on its long side is redrawn at the camera's 1024 px (#149).
        static let photoSide = 2_048
        /// A photo with more pixels than this is not decoded at all.
        static let photoPixels = 100_000_000
    }

    enum ImportError: LocalizedError, Equatable {
        case notNouri
        case newerVersion(Int)
        case tooLarge
        var errorDescription: String? {
            switch self {
            case .notNouri: return "This file isn’t a Nouri export."
            case .newerVersion: return "This backup was made by a newer version of Nouri. Update Nouri on this phone, then try again."
            case .tooLarge: return "This file is larger than any Nouri backup, so it wasn’t opened. Nothing on this phone changed."
            }
        }
    }

    // MARK: - The file as written. Tolerant: older versions lack fields, and one bad record doesn't sink the rest.

    struct FileFood: Decodable, Sendable {
        var foodID: Int?
        var name: String?
        var portion: String?
        var gramsPerUnit: Double?
        var quantity: Double?
        var eatenFraction: Double?
        var grams: Double?
        var addedAt: Date?
        var tag: DataExport.Tag?
        var per100g: Nutrients?
        var nutrients: Nutrients?
    }

    struct FileMeal: Decodable, Sendable {
        /// Calendar date, yyyy-MM-dd (version 2 on).
        var date: String?
        /// The first exports wrote the start of the day as a moment instead.
        var day: Date?
        var meal: String
        var loggedAt: Date?
        var method: String?
        var skipped: Bool?
        var note: String?
        var itemCount: Int?
        var photoJPEG: String?
        var leftoverPhotoJPEG: String?
        var foods: [Lenient<FileFood>]?
    }

    struct FileWater: Decodable, Sendable {
        var date: String?
        var at: Date
        var milliliters: Double?
    }

    /// Decodes a record, or remembers that it couldn't.
    struct Lenient<T: Decodable & Sendable>: Decodable, Sendable {
        let value: T?
        init(from decoder: Decoder) throws {
            value = try? T(from: decoder)
        }
    }

    struct File: Decodable, Sendable {
        var app: String?
        var schemaVersion: Int?
        var exportedAt: Date?
        var profile: Profile?
        var meals: [Lenient<FileMeal>]?
        var water: [Lenient<FileWater>]?
        var favorites: [Lenient<DataExport.ExportedFavorite>]?
        var myFoods: [Lenient<DataExport.ExportedPersonalFood>]?

        enum CodingKeys: String, CodingKey {
            case app, schemaVersion, exportedAt, profile, meals, water, favorites, myFoods
        }

        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            app = try? c.decodeIfPresent(String.self, forKey: .app)
            schemaVersion = try? c.decodeIfPresent(Int.self, forKey: .schemaVersion)
            exportedAt = try? c.decodeIfPresent(Date.self, forKey: .exportedAt)
            profile = try? c.decodeIfPresent(Profile.self, forKey: .profile)
            meals = try? c.decodeIfPresent([Lenient<FileMeal>].self, forKey: .meals)
            water = try? c.decodeIfPresent([Lenient<FileWater>].self, forKey: .water)
            favorites = try? c.decodeIfPresent([Lenient<DataExport.ExportedFavorite>].self, forKey: .favorites)
            myFoods = try? c.decodeIfPresent([Lenient<DataExport.ExportedPersonalFood>].self, forKey: .myFoods)
        }
    }

    // MARK: - The validated plan

    struct PlannedFood: Equatable, Sendable {
        var foodID: Int
        var name: String
        var label: String
        var gramsPerUnit: Double
        var quantity: Double
        var eatenFraction: Double
        var addedAt: Date
        var tag: CGPoint?
        var per100g: Nutrients
    }

    struct PlannedMeal: Equatable, Sendable {
        var dayKey: Int
        var meal: Meal
        var loggedAt: Date
        var method: String
        var skipped: Bool
        var note: String
        var itemCount: Int
        var photo: Data?
        var leftoverPhoto: Data?
        var foods: [PlannedFood]
    }

    struct PlannedWater: Equatable, Sendable {
        var dayKey: Int
        var at: Date
        var milliliters: Double
    }

    struct Plan: Sendable {
        var version: Int
        var exportedAt: Date?
        var profile: Profile?
        var meals: [PlannedMeal] = []
        var water: [PlannedWater] = []
        var favorites: [DataExport.ExportedFavorite] = []
        var myFoods: [DataExport.ExportedPersonalFood] = []
        /// Records left out because they couldn't be read or didn't make sense.
        var invalid = 0
        /// Older backups stored moments, not calendar dates; those were read in this phone's time zone.
        var usedPhoneTimeZone = false

        var hasRecords: Bool { !meals.isEmpty || !water.isEmpty || !favorites.isEmpty || !myFoods.isEmpty }
        /// Replacing needs meals or water to replace with: an empty or unreadable file never wipes the diary.
        var canReplace: Bool { !meals.isEmpty || !water.isEmpty }
    }

    // MARK: - Reading

    static func parse(_ data: Data, now: Date = .now) throws -> Plan {
        guard data.count <= Limits.fileBytes else { throw ImportError.tooLarge }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let file = try decoder.decode(File.self, from: data)
        return try plan(from: file, now: now)
    }

    static func plan(from file: File, now: Date = .now) throws -> Plan {
        guard file.app == "Nouri" || (file.app == nil && file.meals != nil) else { throw ImportError.notNouri }
        let version = file.schemaVersion ?? 1
        if version > supportedVersions.upperBound { throw ImportError.newerVersion(version) }
        guard supportedVersions.contains(version) else { throw ImportError.notNouri }

        guard (file.meals?.count ?? 0) <= Limits.meals, (file.water?.count ?? 0) <= Limits.water,
              (file.favorites?.count ?? 0) <= Limits.favorites, (file.myFoods?.count ?? 0) <= Limits.myFoods
        else { throw ImportError.tooLarge }

        var plan = Plan(version: version, exportedAt: file.exportedAt, profile: file.profile)
        for raw in file.meals ?? [] {
            guard let item = raw.value, let meal = validMeal(item, plan: &plan, now: now) else { plan.invalid += 1; continue }
            plan.meals.append(meal)
        }
        for raw in file.water ?? [] {
            guard let w = raw.value, let sip = validWater(w, plan: &plan, now: now) else { plan.invalid += 1; continue }
            plan.water.append(sip)
        }
        for raw in file.favorites ?? [] {
            guard let f = raw.value, validFavorite(f) else { plan.invalid += 1; continue }
            plan.favorites.append(f)
        }
        for raw in file.myFoods ?? [] {
            guard let f = raw.value, validPersonalFood(f) else { plan.invalid += 1; continue }
            plan.myFoods.append(f)
        }
        return plan
    }

    /// "2026-12-07" → 20261207, only for a real calendar date in a sensible year.
    static func key(for date: String, now: Date = .now) -> Int? {
        let parts = date.split(separator: "-").map { Int($0) }
        // The year is checked before it's multiplied, so a huge one can't overflow (#147).
        guard parts.count == 3, let y = parts[0], let m = parts[1], let d = parts[2],
              (1...9_999).contains(y), (1...12).contains(m), (1...31).contains(d) else { return nil }
        let key = y * 10_000 + m * 100 + d
        return isRealDay(key, now: now) ? key : nil
    }

    /// Rejects February 30th and dates far outside a diary's life.
    static func isRealDay(_ key: Int, now: Date = .now) -> Bool {
        guard CivilDay.isPlausible(key, now: now), let start = CivilDay.start(of: key) else { return false }
        return CivilDay.key(for: start) == key
    }

    private static func finite(_ value: Double, in range: ClosedRange<Double>) -> Bool {
        value.isFinite && range.contains(value)
    }

    static func isSensible(_ n: Nutrients) -> Bool {
        [n.calories, n.fruit, n.vegetables, n.grains, n.protein, n.dairy, n.saturatedFat, n.addedSugar]
            .allSatisfy { finite($0, in: 0...100_000) }
    }

    private static func photo(_ base64: String?) -> (data: Data?, broken: Bool) {
        guard let base64, !base64.isEmpty else { return (nil, false) }
        guard let data = Data(base64Encoded: base64), !data.isEmpty, let checked = checkedPhoto(data) else { return (nil, true) }
        return (checked, false)
    }

    /// A restored photo must be a real image of a sensible size (#149). Photos Nouri made itself (at most 1024 px)
    /// are kept byte for byte, so restoring twice still finds them already here. A larger one is redrawn at 1024 px,
    /// like a camera photo, from a thumbnail, so the full bitmap is never decoded.
    static func checkedPhoto(_ data: Data) -> Data? {
        guard let source = CGImageSourceCreateWithData(data as CFData, [kCGImageSourceShouldCache: false] as CFDictionary),
              CGImageSourceGetCount(source) > 0,
              let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let width = props[kCGImagePropertyPixelWidth] as? Int, let height = props[kCGImagePropertyPixelHeight] as? Int,
              width > 0, height > 0, width * height <= Limits.photoPixels
        else { return nil }
        if max(width, height) <= Limits.photoSide && data.count <= 3 * 1024 * 1024 { return data }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 1024,
            kCGImageSourceShouldCacheImmediately: true
        ]
        guard let thumb = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        let out = NSMutableData()
        guard let dest = CGImageDestinationCreateWithData(out, "public.jpeg" as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(dest, thumb, [kCGImageDestinationLossyCompressionQuality: 0.75] as CFDictionary)
        return CGImageDestinationFinalize(dest) ? out as Data : nil
    }

    private static func validMeal(_ item: FileMeal, plan: inout Plan, now: Date) -> PlannedMeal? {
        guard let meal = Meal(rawValue: item.meal) else { return nil }
        let dayKey: Int
        if let date = item.date {
            guard let k = key(for: date, now: now) else { return nil }
            dayKey = k
        } else if let day = item.day {
            dayKey = CivilDay.key(for: day)
            guard isRealDay(dayKey, now: now) else { return nil }
            plan.usedPhoneTimeZone = true
        } else {
            return nil
        }
        guard let start = CivilDay.start(of: dayKey) else { return nil }
        let main = photo(item.photoJPEG), leftover = photo(item.leftoverPhotoJPEG)
        // A broken photo makes a broken record: its pins would point at nothing.
        if main.broken || leftover.broken { return nil }
        let loggedAt = item.loggedAt ?? start
        var foods: [PlannedFood] = []
        guard (item.foods?.count ?? 0) <= Limits.foodsPerMeal else { return nil }
        for raw in item.foods ?? [] {
            guard let f = raw.value, let food = validFood(f, fallback: loggedAt) else { return nil }
            foods.append(food)
        }
        let count = item.itemCount ?? 0
        guard (0...500).contains(count) else { return nil }
        return PlannedMeal(dayKey: dayKey, meal: meal, loggedAt: loggedAt, method: item.method ?? "",
                           skipped: item.skipped == true && foods.isEmpty && main.data == nil && (item.note ?? "").isEmpty,
                           note: item.note ?? "", itemCount: count,
                           photo: main.data, leftoverPhoto: leftover.data, foods: foods)
    }

    private static func validFood(_ f: FileFood, fallback: Date) -> PlannedFood? {
        let quantity = f.quantity ?? 1
        let label = f.portion ?? Portion.gramsLabel
        let eaten = f.eatenFraction ?? 1
        guard finite(quantity, in: 0.001...5_000), finite(eaten, in: 0...1) else { return nil }
        let gramsPerUnit: Double
        if label == Portion.gramsLabel { gramsPerUnit = 1 }
        else if let g = f.gramsPerUnit { gramsPerUnit = g }
        else if let g = f.grams, g > 0, eaten > 0 { gramsPerUnit = g / (quantity * eaten) }
        else { gramsPerUnit = 100 }
        guard finite(gramsPerUnit, in: 0.01...5_000) else { return nil }
        let per100g: Nutrients
        if let n = f.per100g { per100g = n }
        else if let n = f.nutrients, let g = f.grams, g > 0 { per100g = n.scaled(100 / g) }
        else { per100g = Nutrients() }
        guard isSensible(per100g) else { return nil }
        var tag: CGPoint?
        if let t = f.tag {
            guard finite(t.x, in: 0...1), finite(t.y, in: 0...1) else { return nil }
            tag = CGPoint(x: t.x, y: t.y)
        }
        let name = f.name.flatMap { $0.isEmpty ? nil : $0 } ?? "Food"
        return PlannedFood(foodID: f.foodID ?? 0, name: name, label: label, gramsPerUnit: gramsPerUnit,
                           quantity: quantity, eatenFraction: eaten, addedAt: f.addedAt ?? fallback,
                           tag: tag, per100g: per100g)
    }

    private static func validWater(_ w: FileWater, plan: inout Plan, now: Date) -> PlannedWater? {
        let ml = w.milliliters ?? 0
        guard finite(ml, in: 0...10_000) else { return nil }
        let dayKey: Int
        if let date = w.date {
            // The calendar date written at export wins over re-reading the moment in this phone's zone.
            guard let k = key(for: date, now: now) else { return nil }
            dayKey = k
        } else {
            dayKey = CivilDay.key(for: w.at)
            guard isRealDay(dayKey, now: now) else { return nil }
            plan.usedPhoneTimeZone = true
        }
        return PlannedWater(dayKey: dayKey, at: w.at, milliliters: ml)
    }

    private static func validFavorite(_ f: DataExport.ExportedFavorite) -> Bool {
        !f.name.trimmingCharacters(in: .whitespaces).isEmpty && finite(f.servings, in: 0.25...100)
            && !f.ingredients.isEmpty && f.ingredients.allSatisfy {
                finite($0.quantity, in: 0.001...5_000) && finite($0.gramsPerUnit, in: 0.01...5_000) && isSensible($0.per100g)
            }
    }

    /// The IDs My foods can have: negative, and far from Int.min so arithmetic on them can't overflow (#148).
    static let personalFoodIDs = -1_000_000_000_000 ... -1

    private static func validPersonalFood(_ f: DataExport.ExportedPersonalFood) -> Bool {
        personalFoodIDs.contains(f.foodID) && !f.name.trimmingCharacters(in: .whitespaces).isEmpty && finite(f.servingGrams, in: 0.1...5_000)
            && [f.groupAmount, f.calories, f.saturatedFat, f.addedSugar].allSatisfy { finite($0, in: 0...100_000) }
    }

    // MARK: - What's in the file

    struct Summary: Equatable, Sendable {
        var meals = 0
        var foods = 0
        var photos = 0
        var water = 0
        var favorites = 0
        var myFoods = 0
        var invalid = 0
        var firstDate: String?
        var lastDate: String?
        var hasProfile = false
        var exportedAt: Date?
        var usedPhoneTimeZone = false
    }

    /// Counts only what can actually be restored; `invalid` counts the rest.
    static func summary(of plan: Plan) -> Summary {
        let keys = plan.meals.map(\.dayKey).sorted()
        return Summary(meals: plan.meals.count,
                       foods: plan.meals.reduce(0) { $0 + $1.foods.count },
                       photos: plan.meals.reduce(0) { $0 + ($1.photo == nil ? 0 : 1) + ($1.leftoverPhoto == nil ? 0 : 1) },
                       water: plan.water.count, favorites: plan.favorites.count, myFoods: plan.myFoods.count,
                       invalid: plan.invalid,
                       firstDate: keys.first.map(DataExport.dateString), lastDate: keys.last.map(DataExport.dateString),
                       hasProfile: plan.profile != nil, exportedAt: plan.exportedAt,
                       usedPhoneTimeZone: plan.usedPhoneTimeZone)
    }

    struct Result: Equatable, Sendable {
        var mealsAdded = 0
        var foodsAdded = 0
        /// Records already on the phone.
        var skipped = 0
        /// Records in the file that couldn't be used.
        var invalid = 0
        var waterAdded = 0
        var favoritesAdded = 0
        var myFoodsAdded = 0
        /// A different favorite or food with the same name was already here; both were kept.
        var keptBoth = 0
        /// Photo pins left off because the meal here keeps its own, different photo (#83).
        var pinsLeftOff = 0
        /// Pins put back on foods already here, because their photo came back with this restore (#142).
        var pinsAdded = 0
        var profileRestored = false
    }

    // MARK: - Comparing with the phone

    /// Fingerprints of what's on the phone, enough to recognize records already here.
    struct Snapshot: Sendable {
        struct Slot: Hashable, Sendable {
            var dayKey: Int
            var meal: Meal
        }
        struct FoodPrint: Equatable, Sendable {
            var foodID: Int
            var label: String
            var quantity: Double
            var addedAt: Date
            var hasPin = false
        }
        struct SlotState: Sendable {
            var photo: Data?
            var hasLeftover = false
            var hasNote = false
            var hasCount = false
            var hasMethod = false
            var foods: [FoodPrint] = []
        }
        struct Named: Sendable {
            var foodID = 0
            var name: String
            var print: String
        }
        var meals: [Slot: SlotState] = [:]
        var water: [PlannedWater] = []
        var favorites: [Named] = []
        var myFoods: [Named] = []
    }

    struct MealChange: Sendable {
        var slot: Snapshot.Slot
        var planIndex: Int
        var isNew: Bool
        var setPhoto = false
        var setLeftover = false
        var setNote = false
        var setCount = false
        var setMethod = false
        var foods: [Int] = []
        /// Pins only travel with the photo they were placed on.
        var keepPins = true
        /// Foods already on the phone with no pin, given the file's pin because the file's photo is the one kept (#142).
        var pinFills: [Int] = []
    }

    struct NamedChange: Sendable {
        var index: Int
        var foodID = 0
        var name: String
    }

    struct Changes: Sendable {
        var meals: [MealChange] = []
        var water: [Int] = []
        var favorites: [NamedChange] = []
        var myFoods: [NamedChange] = []
        /// Personal-food IDs from the file that mean a different ID here.
        var idMap: [Int: Int] = [:]
        var result = Result()
    }

    /// Added to a name when a different record with that name is already here.
    static let fromBackup = " (from backup)"

    @MainActor
    static func snapshot(of context: ModelContext, replacingDiary: Bool) -> Snapshot {
        var s = Snapshot()
        if !replacingDiary {
            let entries = ((try? context.fetch(FetchDescriptor<MealEntry>())) ?? []).sorted { $0.loggedAt < $1.loggedAt }
            for e in entries where e.dayKey > 0 {
                // If a slot somehow holds two entries, restores fill the newest.
                s.meals[Snapshot.Slot(dayKey: e.dayKey, meal: e.meal)] = Snapshot.SlotState(
                    photo: e.photo, hasLeftover: e.leftoverPhoto != nil, hasNote: !e.note.isEmpty,
                    hasCount: e.itemCount != 0, hasMethod: !e.method.isEmpty,
                    foods: e.foods.map { .init(foodID: $0.foodID, label: $0.portionLabel, quantity: $0.quantity, addedAt: $0.addedAt,
                                               hasPin: $0.tag != nil) })
            }
            s.water = ((try? context.fetch(FetchDescriptor<WaterSip>())) ?? [])
                .map { PlannedWater(dayKey: $0.dayKey, at: $0.at, milliliters: $0.milliliters) }
        }
        s.favorites = ((try? context.fetch(FetchDescriptor<FavoriteMeal>())) ?? []).map { f in
            Snapshot.Named(name: f.name, print: favoritePrint(servings: f.servings,
                                                              f.sortedFoods.map { ($0.foodID, $0.portionLabel, $0.quantity, $0.gramsPerUnit) }))
        }
        s.myFoods = ((try? context.fetch(FetchDescriptor<PersonalFood>())) ?? []).map {
            Snapshot.Named(foodID: $0.foodID, name: $0.name,
                           print: personalPrint(group: $0.groupRaw, label: $0.servingLabel, grams: $0.servingGrams,
                                                amount: $0.groupAmount, calories: $0.calories,
                                                saturatedFat: $0.saturatedFat, addedSugar: $0.addedSugar))
        }
        return s
    }

    private static func favoritePrint(servings: Double, _ foods: [(Int, String, Double, Double)]) -> String {
        rounded(servings) + "|" + foods.map { "\($0.0):\($0.1):\(rounded($0.2)):\(rounded($0.3))" }.joined(separator: ",")
    }

    private static func personalPrint(group: String, label: String, grams: Double, amount: Double, calories: Double,
                                      saturatedFat: Double, addedSugar: Double) -> String {
        [group, label, rounded(grams), rounded(amount), rounded(calories), rounded(saturatedFat), rounded(addedSugar)]
            .joined(separator: "|")
    }

    private static func rounded(_ v: Double) -> String { String(format: "%.3f", v) }

    /// The same name, or the name an earlier restore gave it when keeping both.
    private static func sameName(_ here: String, _ incoming: String) -> Bool {
        here.caseInsensitiveCompare(incoming) == .orderedSame
            || here.caseInsensitiveCompare(incoming + fromBackup) == .orderedSame
    }

    private static func isTaken(_ name: String, among records: [Snapshot.Named]) -> Bool {
        records.contains { $0.name.caseInsensitiveCompare(name) == .orderedSame }
    }

    private static func samePrint(_ a: Snapshot.FoodPrint, _ b: Snapshot.FoodPrint) -> Bool {
        a.foodID == b.foodID && a.label == b.label && abs(a.quantity - b.quantity) < 0.001
            && abs(a.addedAt.timeIntervalSince(b.addedAt)) < 1
    }

    private struct FoodKey: Hashable {
        var foodID: Int
        var label: String
        init(_ p: Snapshot.FoodPrint) { foodID = p.foodID; label = p.label }
    }

    /// The next My foods ID below every one in use, without overflowing (#148). Deterministic, so the preview
    /// and the restore agree.
    static func freshID(after used: Set<Int>) -> Int {
        let lowest = used.filter { personalFoodIDs.contains($0) }.min() ?? 0
        var id = lowest - 1
        while used.contains(id) || !personalFoodIDs.contains(id) {
            id = id < personalFoodIDs.lowerBound ? -1 : id - 1
            if id == lowest { break }
        }
        return id
    }

    /// Works out every change without touching the phone. Each record here matches at most one record
    /// in the file, so two separate splashes or servings stay two, and restoring twice adds nothing.
    static func compare(_ plan: Plan, with snapshot: Snapshot) -> Changes {
        var changes = Changes()
        changes.result.invalid = plan.invalid
        var s = snapshot

        // My foods first: meals and favorites refer to them by ID.
        var usedIDs = Set(s.myFoods.map(\.foodID))
        for (i, f) in plan.myFoods.enumerated() {
            let print = personalPrint(group: f.group, label: f.servingLabel, grams: f.servingGrams, amount: f.groupAmount,
                                      calories: f.calories, saturatedFat: f.saturatedFat, addedSugar: f.addedSugar)
            if let same = s.myFoods.first(where: { sameName($0.name, f.name) && $0.print == print }) {
                if same.foodID != f.foodID && f.foodID < 0 { changes.idMap[f.foodID] = same.foodID }
                changes.result.skipped += 1
                continue
            }
            var name = f.name
            if isTaken(name, among: s.myFoods) {
                name += fromBackup
                changes.result.keptBoth += 1
            }
            var id = f.foodID
            if !personalFoodIDs.contains(id) || usedIDs.contains(id) {
                // That ID means another food here (or isn't a My foods ID at all): give it a new one.
                id = freshID(after: usedIDs)
                if f.foodID < 0 { changes.idMap[f.foodID] = id }
            }
            usedIDs.insert(id)
            s.myFoods.append(.init(foodID: id, name: name, print: print))
            changes.myFoods.append(.init(index: i, foodID: id, name: name))
            changes.result.myFoodsAdded += 1
        }

        for (i, m) in plan.meals.enumerated() {
            let slot = Snapshot.Slot(dayKey: m.dayKey, meal: m.meal)
            var change = MealChange(slot: slot, planIndex: i, isNew: s.meals[slot] == nil)
            var here = s.meals[slot] ?? Snapshot.SlotState()
            if here.photo == nil, let photo = m.photo { here.photo = photo; change.setPhoto = true }
            if !here.hasLeftover, m.leftoverPhoto != nil { here.hasLeftover = true; change.setLeftover = true }
            if !here.hasNote, !m.note.isEmpty { here.hasNote = true; change.setNote = true }
            if !here.hasCount, m.itemCount != 0 { here.hasCount = true; change.setCount = true }
            if !here.hasMethod, !m.method.isEmpty { here.hasMethod = true; change.setMethod = true }
            change.keepPins = m.photo != nil && here.photo == m.photo
            // Foods here, grouped by food and portion, so matching stays linear for a long file (#150).
            var unmatched: [FoodKey: [Int]] = [:]
            for (k, print) in here.foods.enumerated() { unmatched[FoodKey(print), default: []].append(k) }
            for (j, f) in m.foods.enumerated() {
                let print = Snapshot.FoodPrint(foodID: changes.idMap[f.foodID] ?? f.foodID, label: f.label,
                                               quantity: f.quantity, addedAt: f.addedAt,
                                               hasPin: f.tag != nil && change.keepPins)
                let key = FoodKey(print)
                if let bucket = unmatched[key], let n = bucket.firstIndex(where: { samePrint(here.foods[$0], print) }) {
                    let k = bucket[n]
                    unmatched[key]?.remove(at: n)
                    // Already here. If the photo it was pinned on is the one this meal keeps, bring its pin back too.
                    if change.keepPins, f.tag != nil, !here.foods[k].hasPin {
                        here.foods[k].hasPin = true
                        change.pinFills.append(j)
                    }
                    continue
                }
                change.foods.append(j)
                here.foods.append(print)
                if f.tag != nil && !change.keepPins { changes.result.pinsLeftOff += 1 }
            }
            s.meals[slot] = here
            changes.result.pinsAdded += change.pinFills.count
            let fills = change.setPhoto || change.setLeftover || change.setNote || change.setCount || change.setMethod
                || !change.pinFills.isEmpty
            if change.isNew {
                changes.result.mealsAdded += 1
            } else if change.foods.isEmpty && !fills {
                changes.result.skipped += 1
                continue
            }
            changes.result.foodsAdded += change.foods.count
            changes.meals.append(change)
        }

        var unmatchedWater: [Int: [PlannedWater]] = Dictionary(grouping: s.water, by: \.dayKey)
        for (i, w) in plan.water.enumerated() {
            if let k = unmatchedWater[w.dayKey]?.firstIndex(where: {
                abs($0.at.timeIntervalSince(w.at)) < 1 && abs($0.milliliters - w.milliliters) < 0.5
            }) {
                unmatchedWater[w.dayKey]?.remove(at: k)
                changes.result.skipped += 1
                continue
            }
            changes.water.append(i)
            changes.result.waterAdded += 1
        }

        for (i, f) in plan.favorites.enumerated() {
            let print = favoritePrint(servings: f.servings, f.ingredients.map {
                (changes.idMap[$0.foodID] ?? $0.foodID, $0.portion, $0.quantity, $0.gramsPerUnit)
            })
            if s.favorites.contains(where: { sameName($0.name, f.name) && $0.print == print }) {
                changes.result.skipped += 1
                continue
            }
            var name = f.name
            if isTaken(name, among: s.favorites) {
                name += fromBackup
                changes.result.keptBoth += 1
            }
            s.favorites.append(.init(name: name, print: print))
            changes.favorites.append(.init(index: i, name: name))
            changes.result.favoritesAdded += 1
        }
        return changes
    }

    /// What `apply` would do right now, for the preview.
    @MainActor
    static func preview(_ plan: Plan, replace: Bool, context: ModelContext) -> Result {
        compare(plan, with: snapshot(of: context, replacingDiary: replace)).result
    }

    // MARK: - Applying

    /// Adds the plan to the phone, or replaces meals and water first. Nil when nothing changed:
    /// a replace with nothing to replace with, or a failed save (rolled back, profile untouched).
    @MainActor
    static func apply(_ plan: Plan, replace: Bool, restoreProfile: Bool, context: ModelContext,
                      profileStore: ProfileStore? = nil) -> Result? {
        if replace && !plan.canReplace { return nil }
        let changes = compare(plan, with: snapshot(of: context, replacingDiary: replace))
        var result = changes.result

        var bySlot: [Snapshot.Slot: MealEntry] = [:]
        if replace {
            for entry in (try? context.fetch(FetchDescriptor<MealEntry>())) ?? [] { context.delete(entry) }
            for sip in (try? context.fetch(FetchDescriptor<WaterSip>())) ?? [] { context.delete(sip) }
        } else {
            let entries = ((try? context.fetch(FetchDescriptor<MealEntry>())) ?? []).sorted { $0.loggedAt < $1.loggedAt }
            for e in entries where e.dayKey > 0 { bySlot[Snapshot.Slot(dayKey: e.dayKey, meal: e.meal)] = e }
        }

        for f in changes.myFoods {
            let x = plan.myFoods[f.index]
            let food = PersonalFood(foodID: f.foodID, name: f.name)
            food.groupRaw = x.group
            food.servingLabel = x.servingLabel
            food.servingGrams = x.servingGrams
            food.groupAmount = x.groupAmount
            food.calories = x.calories
            food.saturatedFat = x.saturatedFat
            food.addedSugar = x.addedSugar
            food.createdAt = x.createdAt
            context.insert(food)
        }

        for change in changes.meals {
            let m = plan.meals[change.planIndex]
            let entry: MealEntry
            if let found = bySlot[change.slot] {
                entry = found
            } else {
                guard let start = CivilDay.start(of: m.dayKey) else { continue }
                entry = MealEntry(day: start, meal: m.meal, loggedAt: m.loggedAt)
                entry.dayKey = m.dayKey
                entry.skipped = m.skipped
                context.insert(entry)
                bySlot[change.slot] = entry
            }
            if change.setPhoto { entry.photo = m.photo }
            if change.setLeftover { entry.leftoverPhoto = m.leftoverPhoto }
            if change.setNote { entry.note = m.note }
            if change.setCount { entry.itemCount = m.itemCount }
            if change.setMethod { entry.method = m.method }
            // Foods already here get back the pin they had on this photo (#142).
            for j in change.pinFills {
                let f = m.foods[j]
                guard let tag = f.tag else { continue }
                let id = changes.idMap[f.foodID] ?? f.foodID
                if let food = entry.foods.first(where: {
                    $0.tag == nil && $0.foodID == id && $0.portionLabel == f.label && abs($0.quantity - f.quantity) < 0.001
                        && abs($0.addedAt.timeIntervalSince(f.addedAt)) < 1
                }) {
                    food.tagX = Double(tag.x)
                    food.tagY = Double(tag.y)
                }
            }
            for j in change.foods {
                let f = m.foods[j]
                let portion = f.label == Portion.gramsLabel ? Portion.gram : Portion(label: f.label, grams: f.gramsPerUnit)
                let food = Food.snapshot(id: changes.idMap[f.foodID] ?? f.foodID, name: f.name, per100g: f.per100g, portion: portion)
                let logged = LoggedFood(food: food, portion: portion, quantity: f.quantity, addedAt: f.addedAt,
                                        tag: change.keepPins ? f.tag : nil)
                logged.eatenFraction = f.eatenFraction
                context.insert(logged)
                logged.entry = entry
            }
            // Something real arrived for a slot marked "didn't eat": it isn't skipped any more.
            if !change.foods.isEmpty || change.setPhoto || change.setNote { entry.skipped = false }
        }

        for i in changes.water {
            let w = plan.water[i]
            let sip = WaterSip(at: w.at, milliliters: w.milliliters)
            sip.dayKey = w.dayKey
            context.insert(sip)
        }

        for f in changes.favorites {
            let x = plan.favorites[f.index]
            let made = FavoriteMeal(name: f.name, servings: x.servings, pinned: x.pinned)
            made.createdAt = x.createdAt
            context.insert(made)
            for (i, ing) in x.ingredients.enumerated() {
                let food = FavoriteFood(foodID: changes.idMap[ing.foodID] ?? ing.foodID, name: ing.name, portionLabel: ing.portion,
                                        gramsPerUnit: ing.gramsPerUnit, quantity: ing.quantity, per100g: ing.per100g, order: i)
                context.insert(food)
                food.favorite = made
            }
        }

        guard MealLog.save(context) else { return nil }
        if restoreProfile, let profile = plan.profile, let profileStore {
            profileStore.profile = profile
            ReminderScheduler.refresh(for: profile)
            result.profileRestored = true
        }
        return result
    }
}
