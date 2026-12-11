import Foundation
import SwiftData

/// Saving and using favorite meals and recipes (#71).
@MainActor
enum FavoriteStore {
    struct Ingredient {
        var foodID: Int
        var name: String
        var portion: Portion
        var quantity: Double
        var per100g: Nutrients
    }

    @discardableResult
    static func save(name: String, servings: Double, pinned: Bool = false, ingredients: [Ingredient],
                     context: ModelContext) -> FavoriteMeal? {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !ingredients.isEmpty else { return nil }
        let favorite = FavoriteMeal(name: trimmed, servings: max(0.25, servings), pinned: pinned)
        context.insert(favorite)
        for (i, item) in ingredients.enumerated() {
            let food = FavoriteFood(foodID: item.foodID, name: item.name, portionLabel: item.portion.label,
                                    gramsPerUnit: item.portion.grams, quantity: item.quantity, per100g: item.per100g, order: i)
            context.insert(food)
            food.favorite = favorite
        }
        return MealLog.save(context) ? favorite : nil
    }

    static func ingredients(from drafts: [DraftFood]) -> [Ingredient] {
        drafts.map { Ingredient(foodID: $0.food.id, name: $0.food.name, portion: $0.portion, quantity: $0.quantity, per100g: $0.food.per100g) }
    }

    static func ingredients(from foods: [LoggedFood]) -> [Ingredient] {
        foods.map { f in
            Ingredient(foodID: f.foodID, name: f.name,
                       portion: f.isGrams ? .gram : Portion(label: f.portionLabel, grams: f.gramsPerUnit),
                       quantity: f.quantity * f.eatenFraction, per100g: f.per100g)
        }
    }

    /// The favorite's ingredients as basket items, scaled to the servings had. Uses the food list's
    /// current entry when there is one, otherwise the saved snapshot.
    static func drafts(for favorite: FavoriteMeal, servingsHad: Double, database: FoodDatabase) -> [DraftFood] {
        let factor = max(0, servingsHad) / max(0.25, favorite.servings)
        return favorite.sortedFoods.map { item in
            let food = database.food(id: item.foodID) ?? item.food
            let portion = item.portion.label == Portion.gramsLabel ? Portion.gram
                : (food.portions.first { $0.label == item.portionLabel } ?? item.portion)
            return DraftFood(food: food, portion: portion, quantity: roundQuantity(item.quantity * factor, grams: portion == .gram))
        }
    }

    /// Quarters for portions, whole grams for grams.
    static func roundQuantity(_ q: Double, grams: Bool) -> Double {
        grams ? max(1, q.rounded()) : max(0.25, (q * 4).rounded() / 4)
    }

    /// Pinned first, then the most recently used or made.
    static func ordered(_ favorites: [FavoriteMeal]) -> [FavoriteMeal] {
        favorites.sorted {
            if $0.pinned != $1.pinned { return $0.pinned }
            return ($0.lastUsedAt ?? $0.createdAt) > ($1.lastUsedAt ?? $1.createdAt)
        }
    }

    static func markUsed(_ favorite: FavoriteMeal, context: ModelContext) {
        favorite.lastUsedAt = .now
        _ = MealLog.save(context)
    }
}
