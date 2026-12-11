import Foundation

/// What the diary actually says about one calendar day (#85). Keeps "nothing recorded", "a photo or note
/// without amounts", "didn't eat" and "foods that add up to zero" apart, so no view turns a gap into a zero.
struct DayEvidence: Equatable, Sendable {
    enum Kind: Equatable, Sendable {
        /// Nothing in the diary for this day.
        case nothing
        /// Only "didn't eat" slots.
        case skippedOnly
        /// Photos or notes, but no foods with amounts.
        case noAmounts
        /// At least one food with an amount (which may still add up to zero).
        case foods
    }

    var dayKey: Int
    var kind: Kind
    /// Recorded amounts from foods. Zero unless `kind == .foods`.
    var total: Nutrients
    var foodCount: Int
    var skippedSlots: Int
    /// Slots with a photo or note but no foods.
    var slotsWithoutAmounts: Int
    var entryIDs: [UUID]
    /// Slots whose foods are counted, in meal order.
    var mealsWithFoods: [Meal]

    var hasAmounts: Bool { kind == .foods }

    /// For tests and previews.
    init(dayKey: Int = 0, kind: Kind, total: Nutrients = .zero, foodCount: Int = 0, skippedSlots: Int = 0,
         slotsWithoutAmounts: Int = 0, mealsWithFoods: [Meal] = []) {
        self.dayKey = dayKey
        self.kind = kind
        self.total = total
        self.foodCount = foodCount
        self.skippedSlots = skippedSlots
        self.slotsWithoutAmounts = slotsWithoutAmounts
        self.entryIDs = []
        self.mealsWithFoods = mealsWithFoods
    }

    init(dayKey: Int, entries: [MealEntry]) {
        self.dayKey = dayKey
        let mine = entries.filter { $0.dayKey == dayKey }
        let withFoods = mine.filter { !$0.foods.isEmpty }
        foodCount = withFoods.reduce(0) { $0 + $1.foods.count }
        total = withFoods.reduce(Nutrients.zero) { $0 + $1.nutrients }
        skippedSlots = mine.filter { $0.skipped && $0.foods.isEmpty }.count
        slotsWithoutAmounts = mine.filter { $0.foods.isEmpty && !$0.skipped && ($0.photo != nil || !$0.note.isEmpty) }.count
        entryIDs = mine.map(\.id)
        mealsWithFoods = Array(Set(withFoods.map(\.meal))).sorted { $0.order < $1.order }
        if foodCount > 0 { kind = .foods }
        else if slotsWithoutAmounts > 0 { kind = .noAmounts }
        else if skippedSlots > 0 { kind = .skippedOnly }
        else { kind = .nothing }
    }

    /// One value per day, oldest first.
    static func days(_ keys: [Int], entries: [MealEntry]) -> [DayEvidence] {
        let byDay = Dictionary(grouping: entries, by: \.dayKey)
        return keys.map { DayEvidence(dayKey: $0, entries: byDay[$0] ?? []) }
    }

    /// Averages divide by the days that have recorded amounts, never by empty days.
    static func average(of days: [DayEvidence]) -> (nutrients: Nutrients, days: Int) {
        let counted = days.filter(\.hasAmounts)
        guard !counted.isEmpty else { return (.zero, 0) }
        return (counted.reduce(Nutrients.zero) { $0 + $1.total }.scaled(1 / Double(counted.count)), counted.count)
    }
}
