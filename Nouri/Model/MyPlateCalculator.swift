import Foundation

/// Daily MyPlate amounts. Ported from the Portion Size `myplate-calculator.js`:
/// Dietary Reference Intakes EER equations, USDA tables A3-2 (healthy U.S.) and A3-5 (Mediterranean).
struct PlateTargets: Equatable, Sendable {
    var calories: Int
    var fruit: Double
    var vegetables: Double
    var grains: Double
    var protein: Double
    var dairy: Double
    var saturatedFat: Int
    var addedSugar: Int
    /// False when the profile is incomplete and defaults are shown.
    var isPersonal: Bool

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

    static let fallback = PlateTargets(calories: 1600, fruit: 1.5, vegetables: 2, grains: 5, protein: 5, dairy: 3,
                                       saturatedFat: 20, addedSugar: 25, isPersonal: false)
}

enum MyPlateCalculator {
    private struct Level { let cal: Int; let fruit, veg, grain, protein, dairy: Double }

    private static let usdaLevels: [Level] = [
        Level(cal: 1000, fruit: 1, veg: 1, grain: 3, protein: 2, dairy: 2.5),
        Level(cal: 1200, fruit: 1, veg: 1.5, grain: 4, protein: 3, dairy: 2.5),
        Level(cal: 1400, fruit: 1.5, veg: 1.5, grain: 5, protein: 4, dairy: 2.5),
        Level(cal: 1600, fruit: 1.5, veg: 2, grain: 5, protein: 5, dairy: 3),
        Level(cal: 1800, fruit: 1.5, veg: 2.5, grain: 6, protein: 5, dairy: 3),
        Level(cal: 2000, fruit: 2, veg: 2.5, grain: 6, protein: 5.5, dairy: 3),
        Level(cal: 2200, fruit: 2, veg: 3, grain: 7, protein: 6, dairy: 3),
        Level(cal: 2400, fruit: 2, veg: 3, grain: 8, protein: 6.5, dairy: 3),
        Level(cal: 2600, fruit: 2, veg: 3.5, grain: 9, protein: 6.5, dairy: 3),
        Level(cal: 2800, fruit: 2.5, veg: 3.5, grain: 10, protein: 7, dairy: 3),
        Level(cal: 3000, fruit: 2.5, veg: 4, grain: 10, protein: 7, dairy: 3),
        Level(cal: 3200, fruit: 2.5, veg: 4, grain: 10, protein: 7, dairy: 3)
    ]

    private static let mediterraneanLevels: [Level] = [
        Level(cal: 1000, fruit: 1, veg: 1, grain: 3, protein: 2, dairy: 2),
        Level(cal: 1200, fruit: 1, veg: 1.5, grain: 4, protein: 3, dairy: 2.5),
        Level(cal: 1400, fruit: 1.5, veg: 1.5, grain: 5, protein: 4, dairy: 2.5),
        Level(cal: 1600, fruit: 2, veg: 2, grain: 5, protein: 5.5, dairy: 2),
        Level(cal: 1800, fruit: 2, veg: 2.5, grain: 6, protein: 6, dairy: 2),
        Level(cal: 2000, fruit: 2.5, veg: 2.5, grain: 6, protein: 6.5, dairy: 2),
        Level(cal: 2200, fruit: 2.5, veg: 3, grain: 7, protein: 7, dairy: 2),
        Level(cal: 2400, fruit: 2.5, veg: 3, grain: 8, protein: 7.5, dairy: 2.5),
        Level(cal: 2600, fruit: 2.5, veg: 3.5, grain: 9, protein: 7.5, dairy: 2.5),
        Level(cal: 2800, fruit: 3, veg: 3.5, grain: 10, protein: 8, dairy: 2.5),
        Level(cal: 3000, fruit: 3, veg: 4, grain: 10, protein: 8, dairy: 2.5),
        Level(cal: 3200, fruit: 3, veg: 4, grain: 10, protein: 8, dairy: 2.5)
    ]

    static func targets(for profile: Profile) -> PlateTargets {
        guard let sex = profile.sex, let age = profile.age,
              let heightCm = profile.heightCm, let weightKg = profile.weightKg,
              age > 0, heightCm > 0, weightKg > 0 else { return .fallback }

        let female = sex == .female
        let w = weightKg
        let h = heightCm / 100
        let a = Double(age)

        // Estimated energy requirement (same branches as the original app).
        let eer: Double
        if age >= 1 && age <= 3 {
            eer = (89 * w - 100) + 20
        } else if age > 3 && age <= 8 {
            eer = female ? 135.3 - 30.8 * a + (10 * w + 934 * h) + 20
                         : 88.5 - 61.9 * a + (15.91 * w + 701 * h) + 20
        } else if age >= 9 && age <= 18 {
            eer = female ? 135.3 - 30.8 * a + (10 * w + 934 * h) + 25
                         : 88.5 - 61.9 * a + (15.91 * w + 701 * h) + 25
        } else if age >= 19 {
            eer = female ? 354 - 6.91 * a + (9.36 * w + 726 * h)
                         : 662 - 9.53 * a + (15.91 * w + 540 * h)
        } else {
            return .fallback
        }

        // Physical-activity coefficient.
        let level: Int  // 0 sedentary, 1 low active, 3 very active
        switch profile.activity {
        case .lessThan30: level = 0
        case .between30And60: level = 1
        case .moreThan60: level = 3
        }
        let coefficients: [Double]
        if age >= 19 {
            coefficients = female ? [1.00, 1.12, 1.27, 1.45] : [1.00, 1.11, 1.25, 1.48]
        } else if age >= 3 {
            coefficients = female ? [1.00, 1.16, 1.31, 1.56] : [1.00, 1.13, 1.26, 1.42]
        } else {
            return .fallback
        }

        var calories = Int((eer * coefficients[level]).rounded())

        switch profile.weightGoal {
        case .lose: calories -= 500
        case .gain: calories += 500
        case .maintain: break
        }

        switch profile.lifeStage {
        case .pregnant:
            switch profile.trimester {
            case .first: break
            case .second: calories += 340
            case .third: calories += 452
            }
        case .breastfeeding:
            calories += profile.breastfeedingStage == .first6months ? 330 : 400
        case .none: break
        }

        calories = max(1000, calories)

        let levels = profile.plan == .mediterranean ? mediterraneanLevels : usdaLevels
        let row = levels.first { calories <= $0.cal } ?? levels[levels.count - 1]
        var dairy = row.dairy
        if profile.plan == .usda {
            if age >= 3 && age <= 8 { dairy = 2.5 } else if age >= 9 && age <= 18 { dairy = 3 }
        }

        return PlateTargets(
            calories: calories,
            fruit: row.fruit,
            vegetables: row.veg,
            grains: row.grain,
            protein: row.protein,
            dairy: dairy,
            saturatedFat: Int((Double(calories) * 0.1 / 9).rounded()),
            addedSugar: Int((Double(calories) * 0.1 / 4).rounded()),
            isPersonal: true
        )
    }
}
