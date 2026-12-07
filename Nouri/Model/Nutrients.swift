import Foundation

/// Nutrition for an amount of food. Food-group amounts use MyPlate units:
/// fruit, vegetables and dairy in cup-equivalents; grains and protein in ounce-equivalents.
struct Nutrients: Codable, Hashable, Sendable {
    var calories: Double = 0
    var fruit: Double = 0
    var vegetables: Double = 0
    var grains: Double = 0
    var protein: Double = 0
    var dairy: Double = 0
    var saturatedFat: Double = 0
    var addedSugar: Double = 0

    static let zero = Nutrients()

    static func + (lhs: Nutrients, rhs: Nutrients) -> Nutrients {
        Nutrients(
            calories: lhs.calories + rhs.calories,
            fruit: lhs.fruit + rhs.fruit,
            vegetables: lhs.vegetables + rhs.vegetables,
            grains: lhs.grains + rhs.grains,
            protein: lhs.protein + rhs.protein,
            dairy: lhs.dairy + rhs.dairy,
            saturatedFat: lhs.saturatedFat + rhs.saturatedFat,
            addedSugar: lhs.addedSugar + rhs.addedSugar
        )
    }

    func scaled(_ factor: Double) -> Nutrients {
        Nutrients(
            calories: calories * factor,
            fruit: fruit * factor,
            vegetables: vegetables * factor,
            grains: grains * factor,
            protein: protein * factor,
            dairy: dairy * factor,
            saturatedFat: saturatedFat * factor,
            addedSugar: addedSugar * factor
        )
    }

    func amount(for group: FoodGroup) -> Double {
        switch group {
        case .fruit: return fruit
        case .vegetables: return vegetables
        case .grains: return grains
        case .protein: return protein
        case .dairy: return dairy
        case .other: return 0
        }
    }
}

/// The five MyPlate food groups, plus "other" for oils, sweets and drinks.
enum FoodGroup: String, CaseIterable, Codable, Identifiable, Sendable {
    case fruit, vegetables, grains, protein, dairy, other

    var id: String { rawValue }

    var name: String {
        switch self {
        case .fruit: return "Fruit"
        case .vegetables: return "Vegetables"
        case .grains: return "Grains"
        case .protein: return "Protein"
        case .dairy: return "Dairy"
        case .other: return "Other"
        }
    }

    /// MyPlate unit for the group.
    var unit: String {
        switch self {
        case .fruit, .vegetables, .dairy: return "cup-eq."
        case .grains, .protein: return "oz-eq."
        case .other: return ""
        }
    }

    static let plateGroups: [FoodGroup] = [.fruit, .vegetables, .grains, .protein, .dairy]
}

extension Nutrients {
    /// Plate shapes for this nutrition: one per food group present, sized by amount.
    /// Ounce-equivalents count half so 2 oz of grains looks like 1 cup of fruit.
    func plateAmounts() -> [(FoodGroup, Double)] {
        var result: [(FoodGroup, Double)] = []
        for group in FoodGroup.plateGroups {
            var amount = self.amount(for: group)
            if group == .grains || group == .protein { amount /= 2 }
            if amount >= 0.05 { result.append((group, amount)) }
        }
        if result.isEmpty && calories > 0 {
            result.append((.other, min(1.2, max(0.2, calories / 200))))
        }
        return result
    }

    var dominantGroup: FoodGroup? {
        plateAmounts().max { $0.1 < $1.1 }?.0
    }
}
