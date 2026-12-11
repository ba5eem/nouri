import Foundation
import SwiftData

/// One "I had water". The amount is optional: most splashes are just a tap.
@Model
final class WaterSip {
    var id: UUID = UUID()
    var at: Date = Date()
    /// Calendar date as yyyymmdd, like `MealEntry.dayKey`.
    var dayKey: Int = 0
    /// Milliliters if the person chose an amount with a long press; 0 = not said.
    var milliliters: Double = 0

    init(at: Date = .now, milliliters: Double = 0) {
        self.at = at
        self.dayKey = CivilDay.key(for: at)
        self.milliliters = milliliters
    }
}

/// The long-press choices. Saying how much is never needed.
enum WaterAmount: Int, CaseIterable, Identifiable, Sendable {
    case sips = 100, glass = 250, bigGlass = 350, bottle = 500, bigBottle = 1000
    var id: Int { rawValue }
    var milliliters: Double { Double(rawValue) }

    var name: String {
        switch self {
        case .sips: return "A few sips"
        case .glass: return "A glass"
        case .bigGlass: return "A big glass"
        case .bottle: return "A bottle"
        case .bigBottle: return "A big bottle"
        }
    }

    var symbol: String {
        switch self {
        case .sips: return "drop"
        case .glass, .bigGlass: return "cup.and.saucer"
        case .bottle, .bigBottle: return "waterbottle"
        }
    }

    func label(units: UnitSystem) -> String {
        "\(name) · \(WaterAmount.format(milliliters, units: units))"
    }

    static func format(_ ml: Double, units: UnitSystem) -> String {
        switch units {
        case .metric: return ml >= 1000 ? "\((ml / 1000).formatted(.number.precision(.fractionLength(0...1)))) L" : "\(Int(ml.rounded())) ml"
        case .imperial: return "\(Int((ml / 29.5735).rounded())) oz"
        }
    }
}

/// Adding and taking back water.
@MainActor
enum WaterLog {
    /// Adds a splash on `date`'s day. Its time is kept strictly after the day's latest splash, in whole seconds,
    /// so creation order survives even when several are added to a past day at the same noon (#65).
    @discardableResult
    static func add(_ amount: WaterAmount? = nil, at date: Date = .now, context: ModelContext) -> WaterSip? {
        let key = CivilDay.key(for: date)
        let sameDay = ((try? context.fetch(FetchDescriptor<WaterSip>())) ?? []).filter { $0.dayKey == key }
        let time = orderedTime(for: date, after: sameDay.map(\.at).max())
        let sip = WaterSip(at: time, milliliters: amount?.milliliters ?? 0)
        sip.dayKey = key
        context.insert(sip)
        guard MealLog.save(context) else { return nil }
        UsageLog.shared.tap(amount == nil ? "water" : "water-amount")
        return sip
    }

    /// `date`, or one second after `latest` if that's later, on a whole second.
    static func orderedTime(for date: Date, after latest: Date?) -> Date {
        let whole = Date(timeIntervalSinceReferenceDate: date.timeIntervalSinceReferenceDate.rounded(.down))
        guard let latest else { return whole }
        let next = Date(timeIntervalSinceReferenceDate: latest.timeIntervalSinceReferenceDate.rounded(.down) + 1)
        return max(whole, next)
    }

    /// Takes back the latest splash of that day.
    @discardableResult
    static func removeLast(on dayKey: Int, from sips: [WaterSip], context: ModelContext) -> Bool {
        guard let last = sips.filter({ $0.dayKey == dayKey }).max(by: { $0.at < $1.at }) else { return false }
        context.delete(last)
        return MealLog.save(context)
    }

    static func sips(on dayKey: Int, in sips: [WaterSip]) -> [WaterSip] {
        sips.filter { $0.dayKey == dayKey }.sorted { $0.at < $1.at }
    }

    /// A splash without an amount counts as a glass.
    static let unsaidMilliliters = 250.0

    /// Roughly how much to drink in a day, from the Dietary Reference Intakes for water (total water less what
    /// food provides, about 80% from drinks). Used only to know when the drop has done its job; never shown.
    static func enough(for profile: Profile) -> Double {
        if let age = profile.age, age < 14 {
            if age < 4 { return 900 }
            if age < 9 { return 1200 }
            return profile.sex == .male ? 1800 : 1600
        }
        switch ProfileLimits.effectiveLifeStage(profile) {
        case .pregnant: return 2300
        case .breastfeeding: return 3100
        case .none: return profile.sex == .male ? 3000 : 2200
        }
    }

    /// 0…1: how far along today's water is. Only drives the drop's size.
    static func progress(_ sips: [WaterSip], enough: Double) -> Double {
        guard enough > 0 else { return 0 }
        let total = sips.reduce(0) { $0 + ($1.milliliters > 0 ? $1.milliliters : unsaidMilliliters) }
        return min(1, total / enough)
    }

    /// Short, playful lines for a splash. Never about amounts.
    /// Said once, when the drop turns into a wave (#108). No numbers.
    static let wateredCheers = ["Nice work! You met your water for today.",
                                "That’s your recommended water for today. Nice work!",
                                "All watered for today. Nice work!"]
    static let cheers = ["Splash!", "Ahh, refreshing!", "Glug glug!", "Wavy!", "Hydro hero!", "So fresh!", "Drip drop!"]
}
