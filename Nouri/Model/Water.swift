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
    @discardableResult
    static func add(_ amount: WaterAmount? = nil, at date: Date = .now, context: ModelContext) -> WaterSip? {
        let sip = WaterSip(at: date, milliliters: amount?.milliliters ?? 0)
        context.insert(sip)
        guard MealLog.save(context) else { return nil }
        UsageLog.shared.tap(amount == nil ? "water" : "water-amount")
        return sip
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

    /// Short, playful lines for a splash. Never about amounts.
    static let cheers = ["Splash!", "Ahh, refreshing!", "Glug glug!", "Wavy!", "Hydro hero!", "So fresh!", "Drip drop!"]
}
