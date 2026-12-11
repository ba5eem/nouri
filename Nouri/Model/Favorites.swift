import Foundation
import SwiftData

/// A saved meal or recipe (#71): its ingredients as logged, and how many servings they make.
@Model
final class FavoriteMeal {
    var id: UUID = UUID()
    var name: String = ""
    /// Pinned favorites come first in the log sheet.
    var pinned: Bool = false
    /// How many servings the saved ingredients make. Logging scales by servings had ÷ this.
    var servings: Double = 1
    var createdAt: Date = Date()
    var lastUsedAt: Date? = nil
    @Relationship(deleteRule: .cascade, inverse: \FavoriteFood.favorite)
    var foods: [FavoriteFood] = []

    init(name: String, servings: Double = 1, pinned: Bool = false) {
        self.name = name
        self.servings = servings
        self.pinned = pinned
    }

    var sortedFoods: [FavoriteFood] { foods.sorted { $0.order < $1.order } }

    /// Nutrition for one serving.
    var perServing: Nutrients {
        foods.reduce(Nutrients.zero) { $0 + $1.nutrients }.scaled(1 / max(servings, 0.25))
    }
}

/// One ingredient of a favorite, a snapshot like `LoggedFood`.
@Model
final class FavoriteFood {
    var foodID: Int = 0
    var name: String = ""
    var portionLabel: String = ""
    var gramsPerUnit: Double = 100
    var quantity: Double = 1
    var per100g: Nutrients = Nutrients()
    var order: Int = 0
    var favorite: FavoriteMeal?

    init(foodID: Int, name: String, portionLabel: String, gramsPerUnit: Double, quantity: Double, per100g: Nutrients, order: Int) {
        self.foodID = foodID
        self.name = name
        self.portionLabel = portionLabel
        self.gramsPerUnit = gramsPerUnit
        self.quantity = quantity
        self.per100g = per100g
        self.order = order
    }

    var nutrients: Nutrients { per100g.scaled(gramsPerUnit * quantity / 100) }

    var food: Food {
        Food.snapshot(id: foodID, name: name, per100g: per100g, portion: portion)
    }

    var portion: Portion {
        portionLabel == Portion.gramsLabel ? .gram : Portion(label: portionLabel, grams: gramsPerUnit)
    }
}

/// A food the person added from a package label (#72). Amounts are per serving.
@Model
final class PersonalFood {
    var id: UUID = UUID()
    /// Negative, so it never meets a USDA food code. Stored in `LoggedFood.foodID`.
    var foodID: Int = -1
    var name: String = ""
    var groupRaw: String = FoodGroup.other.rawValue
    var servingLabel: String = "1 serving"
    var servingGrams: Double = 100
    /// Food-group amount in one serving, in MyPlate units (cup- or ounce-equivalents).
    var groupAmount: Double = 0
    var calories: Double = 0
    var saturatedFat: Double = 0
    var addedSugar: Double = 0
    var createdAt: Date = Date()

    init(foodID: Int, name: String) {
        self.foodID = foodID
        self.name = name
    }

    var group: FoodGroup {
        get { FoodGroup(rawValue: groupRaw) ?? .other }
        set { groupRaw = newValue.rawValue }
    }

    /// Nutrition for one serving.
    var perServing: Nutrients {
        var n = Nutrients(calories: calories, saturatedFat: saturatedFat, addedSugar: addedSugar)
        switch group {
        case .fruit: n.fruit = groupAmount
        case .vegetables: n.vegetables = groupAmount
        case .grains: n.grains = groupAmount
        case .protein: n.protein = groupAmount
        case .dairy: n.dairy = groupAmount
        case .other: break
        }
        return n
    }

    var food: Food {
        let grams = max(1, servingGrams)
        let serving = Portion(label: servingLabel.isEmpty ? "1 serving" : servingLabel, grams: grams)
        return Food(id: foodID, name: name, synonyms: [], category: "My food", foodType: "", sizeTemplate: "",
                    priority: 10, per100g: perServing.scaled(100 / grams), portions: [serving], simplifiedName: name.lowercased())
    }

    /// A new id: negative and not used by another personal food.
    static func newFoodID(existing: [PersonalFood]) -> Int {
        let used = Set(existing.map(\.foodID))
        var id = -Int.random(in: 1_000...999_999_999)
        while used.contains(id) { id = -Int.random(in: 1_000...999_999_999) }
        return id
    }

    /// Friendly amounts for "how much of that group in one serving".
    static func amountChoices(for group: FoodGroup) -> [(label: String, value: Double)] {
        switch group {
        case .fruit, .vegetables, .dairy:
            return [("¼ cup", 0.25), ("½ cup", 0.5), ("1 cup", 1), ("1½ cups", 1.5), ("2 cups", 2)]
        case .grains, .protein:
            return [("½ oz", 0.5), ("1 oz", 1), ("2 oz", 2), ("3 oz", 3), ("4 oz", 4)]
        case .other:
            return []
        }
    }

    static func defaultAmount(for group: FoodGroup) -> Double {
        switch group {
        case .fruit, .vegetables: return 0.5
        case .dairy: return 1
        case .grains: return 1
        case .protein: return 2
        case .other: return 0
        }
    }
}

extension Food {
    /// A food rebuilt from what a meal saved, for when it isn't in the bundled list (personal or removed foods).
    static func snapshot(id: Int, name: String, per100g: Nutrients, portion: Portion) -> Food {
        Food(id: id, name: name, synonyms: [], category: id < 0 ? "My food" : "", foodType: "", sizeTemplate: "",
             priority: 0, per100g: per100g, portions: portion.label == Portion.gramsLabel ? [] : [portion],
             simplifiedName: name.lowercased())
    }

    static func snapshot(of logged: LoggedFood) -> Food {
        snapshot(id: logged.foodID, name: logged.name, per100g: logged.per100g,
                 portion: logged.isGrams ? .gram : Portion(label: logged.portionLabel, grams: logged.gramsPerUnit))
    }
}
