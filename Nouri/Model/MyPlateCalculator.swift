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
              ProfileLimits.age.contains(Double(age)),
              ProfileLimits.heightCm.contains(heightCm),
              ProfileLimits.weightKg.contains(weightKg) else { return .fallback }
        // Under 3 the original app used general amounts; kept.
        guard age >= 3 else { return .fallback }

        let female = sex == .female
        let pa = activityCoefficient(profile.activity, age: age, female: female)
        guard let eer = estimatedEnergy(age: age, female: female, kg: weightKg, meters: heightCm / 100, pa: pa) else {
            return .fallback
        }
        var calories = eer.safeInt

        switch profile.weightGoal {
        case .lose: calories -= 500
        case .gain: calories += 500
        case .maintain: break
        }

        // Pregnancy and breastfeeding only count for a female profile of child-bearing age,
        // even if an older saved profile still holds one (#35).
        switch ProfileLimits.effectiveLifeStage(profile) {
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
            saturatedFat: ((Double(calories) * 0.1 / 9)).safeInt,
            addedSugar: ((Double(calories) * 0.1 / 4)).safeInt,
            isPersonal: true
        )
    }

    /// Estimated Energy Requirement, IOM Dietary Reference Intakes (2005), equations for ages 3 and up.
    /// The activity coefficient multiplies only the weight and height terms (#16):
    ///   women 19+:  354 − 6.91·age + PA·(9.36·kg + 726·m)
    ///   men 19+:    662 − 9.53·age + PA·(15.91·kg + 539.6·m)
    ///   girls 3–18: 135.3 − 30.8·age + PA·(10·kg + 934·m) + 20 (3–8) or + 25 (9–18)
    ///   boys 3–18:  88.5 − 61.9·age + PA·(26.7·kg + 903·m) + 20 (3–8) or + 25 (9–18)
    static func estimatedEnergy(age: Int, female: Bool, kg: Double, meters: Double, pa: Double) -> Double? {
        let a = Double(age)
        let value: Double
        switch age {
        case 3...18:
            let deposition: Double = age <= 8 ? 20 : 25
            value = female
                ? 135.3 - 30.8 * a + pa * (10 * kg + 934 * meters) + deposition
                : 88.5 - 61.9 * a + pa * (26.7 * kg + 903 * meters) + deposition
        case 19...:
            value = female
                ? 354 - 6.91 * a + pa * (9.36 * kg + 726 * meters)
                : 662 - 9.53 * a + pa * (15.91 * kg + 539.6 * meters)
        default:
            return nil
        }
        return value.isFinite ? value : nil
    }

    /// DRI physical-activity coefficients. Nouri's three activity choices map to sedentary, low active and very active.
    static func activityCoefficient(_ activity: Activity, age: Int, female: Bool) -> Double {
        let table: [Double]
        if age >= 19 {
            table = female ? [1.00, 1.12, 1.27, 1.45] : [1.00, 1.11, 1.25, 1.48]
        } else {
            table = female ? [1.00, 1.16, 1.31, 1.56] : [1.00, 1.13, 1.26, 1.42]
        }
        switch activity {
        case .lessThan30: return table[0]
        case .between30And60: return table[1]
        case .moreThan60: return table[3]
        }
    }
}

/// Valid ranges for profile values. Out-of-range or legacy values fall back to general amounts.
enum ProfileLimits {
    static let age: ClosedRange<Double> = 1...120
    static let heightCm: ClosedRange<Double> = 50...250
    static let weightKg: ClosedRange<Double> = 10...350

    /// Life stage that applies: only for a female profile aged 9–60.
    static func effectiveLifeStage(_ profile: Profile) -> LifeStage {
        guard profile.sex == .female, let age = profile.age, (9...60).contains(age) else { return .none }
        return profile.lifeStage
    }
}
