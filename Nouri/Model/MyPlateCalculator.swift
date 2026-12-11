import Foundation

/// Daily food-group amounts from an energy estimate (2023 DRI equations for adults, 2005 for ages 3–18).
/// The default follows the Dietary Guidelines for Americans 2025–2030 (#113); the other patterns are listed
/// with their sources on `EatingPlan`.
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

    /// General amounts before the profile is filled in: the DGA 2025–2030 amounts for a 2,000-calorie day.
    /// Protein foods use 5.5 oz-eq until a weight is known.
    static let fallback = PlateTargets(calories: 2000, fruit: 2, vegetables: 3, grains: 3, protein: 5.5, dairy: 3,
                                       saturatedFat: 22, addedSugar: 30, isPersonal: false)
}

enum MyPlateCalculator {
    private struct Level { let cal: Int; let fruit, veg, grain, protein, dairy: Double }

    /// DGA 2020–2025 Table A3-2, Healthy U.S.-Style. Kept for reference and older tests; no longer offered.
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

    /// DGA 2020–2025 Table A3-4, Healthy Vegetarian Dietary Pattern for ages 2 and older (#109).
    private static let vegetarianLevels: [Level] = [
        Level(cal: 1000, fruit: 1, veg: 1, grain: 3, protein: 1, dairy: 2),
        Level(cal: 1200, fruit: 1, veg: 1.5, grain: 4, protein: 1.5, dairy: 2.5),
        Level(cal: 1400, fruit: 1.5, veg: 1.5, grain: 5, protein: 2, dairy: 2.5),
        Level(cal: 1600, fruit: 1.5, veg: 2, grain: 5.5, protein: 2.5, dairy: 3),
        Level(cal: 1800, fruit: 1.5, veg: 2.5, grain: 6.5, protein: 3, dairy: 3),
        Level(cal: 2000, fruit: 2, veg: 2.5, grain: 6.5, protein: 3.5, dairy: 3),
        Level(cal: 2200, fruit: 2, veg: 3, grain: 7.5, protein: 3.5, dairy: 3),
        Level(cal: 2400, fruit: 2, veg: 3, grain: 8.5, protein: 4, dairy: 3),
        Level(cal: 2600, fruit: 2, veg: 3.5, grain: 9.5, protein: 4.5, dairy: 3),
        Level(cal: 2800, fruit: 2.5, veg: 3.5, grain: 10.5, protein: 5, dairy: 3),
        Level(cal: 3000, fruit: 2.5, veg: 4, grain: 10.5, protein: 5.5, dairy: 3),
        Level(cal: 3200, fruit: 2.5, veg: 4, grain: 10.5, protein: 6, dairy: 3)
    ]

    /// NHLBI DASH eating plan ("What's on Your Plate?" sheets for 1,200, 1,400–1,600, 1,800–2,000 and 2,600 kcal),
    /// converted from DASH servings using the sheets' serving sizes (#112):
    /// grains 1 serving = 1 oz-eq; vegetables and fruit 1 serving = ½ cup-eq; dairy 1 serving = 1 cup-eq;
    /// meat, fish, poultry, eggs 1 serving = 1 oz-eq; nuts, seeds, legumes 1 serving ≈ 2½ oz-eq, spread over the week.
    /// Ranges use their middle. Rounded to the nearest ½.
    private static let dashLevels: [Level] = [
        Level(cal: 1200, fruit: 2, veg: 2, grain: 4.5, protein: 4, dairy: 2.5),     // 4–5, 3–4, 3–4, 2–3, ≤3 + 3/wk
        Level(cal: 1600, fruit: 2, veg: 2, grain: 5.5, protein: 5, dairy: 2.5),     // 5–6, 3–4, 4, 2–3, ≤3–4 + 3–4/wk
        Level(cal: 2000, fruit: 2.5, veg: 2.5, grain: 7, protein: 7.5, dairy: 2.5), // 6–8, 4–5, 4–5, 2–3, ≤6 + 4–5/wk
        Level(cal: 2600, fruit: 3, veg: 3, grain: 10.5, protein: 8.5, dairy: 3)     // 10–11, 5–6, 5–6, 3, ≤6 + 1/day
    ]

    static func half(_ value: Double) -> Double { (value * 2).rounded() / 2 }

    /// Dietary Guidelines for Americans 2025–2030 (#113). It gives amounts for a 2,000-calorie day, "adjusting as
    /// needed based on your individual caloric requirements", so they scale with the energy estimate:
    /// vegetables 3, fruits 2, dairy 3, whole grains 2–4 (3 at 2,000 kcal, kept within 2–4) servings; a serving
    /// counts as one cup- or ounce-equivalent. Dairy stays at 4 or less. Protein: 1.2 g per kg of body weight (the low end of 1.2–1.6), using no more than
    /// the weight at a BMI of 25 for the person's height, minus about 8 g per cup of dairy, at about 7 g per
    /// ounce-equivalent of protein foods.
    static func guidelines2025(calories: Int, kg: Double, cm: Double) -> (fruit: Double, veg: Double, grain: Double,
                                                                          protein: Double, dairy: Double) {
        let scale = Double(calories) / 2000
        let dairy = min(4, max(1.5, half(3 * scale)))
        let meters = cm / 100
        let referenceKg = min(kg, 25 * meters * meters)
        let proteinGrams = 1.2 * referenceKg
        let protein = max(2, half((proteinGrams - 8 * dairy) / 7))
        return (fruit: max(1, half(2 * scale)), veg: max(1, half(3 * scale)), grain: min(4, max(2, half(3 * scale))),
                protein: protein, dairy: dairy)
    }

    private static func row(_ levels: [Level], _ calories: Int) -> Level {
        levels.first { calories <= $0.cal } ?? levels[levels.count - 1]
    }

    static func targets(for profile: Profile) -> PlateTargets {
        guard let sex = profile.sex, let age = profile.age,
              let heightCm = profile.heightCm, let weightKg = profile.weightKg,
              ProfileLimits.age.contains(Double(age)),
              ProfileLimits.heightCm.contains(heightCm),
              ProfileLimits.weightKg.contains(weightKg) else { return .fallback }
        // Under 3 the original app used general amounts; kept.
        guard age >= 3 else { return .fallback }

        let female = sex == .female
        let estimate: Double?
        if age >= 19 {
            estimate = adultEnergy(age: age, female: female, cm: heightCm, kg: weightKg, activity: profile.activity)
        } else {
            let pa = activityCoefficient(profile.activity, age: age, female: female)
            estimate = estimatedEnergy(age: age, female: female, kg: weightKg, meters: heightCm / 100, pa: pa)
        }
        guard let eer = estimate else { return .fallback }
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

        let base = guidelines2025(calories: calories, kg: weightKg, cm: heightCm)
        var fruit = base.fruit, veg = base.veg, grains = base.grain, protein = base.protein, dairy = base.dairy
        switch profile.plan {
        case .usda:
            break
        case .mediterranean, .vegetarian:
            let r = row(profile.plan == .mediterranean ? mediterraneanLevels : vegetarianLevels, calories)
            (fruit, veg, grains, protein, dairy) = (r.fruit, r.veg, r.grain, r.protein, r.dairy)
            if profile.plan == .vegetarian {  // Table A3-4 shares Table A3-2's age footnote for dairy
                if age >= 3 && age <= 8 { dairy = 2.5 } else if age >= 9 && age <= 18 { dairy = 3 }
            }
        case .dash:
            let r = row(dashLevels, calories)
            let scale = calories > 2600 ? Double(calories) / 2600 : 1  // above the last sheet, scale it up
            (fruit, veg, grains, protein, dairy) = (half(r.fruit * scale), half(r.veg * scale), half(r.grain * scale),
                                                     half(r.protein * scale), half(r.dairy * scale))
        case .paleo:
            // Nouri's adaptation (#112): no grains or dairy; half again as many vegetables and a quarter more protein foods.
            (veg, grains, protein, dairy) = (half(base.veg * 1.5), 0, half(base.protein * 1.25), 0)
        case .keto:
            // Nouri's adaptation (#112): no grains, a little fruit (berries), non-starchy vegetables, protein foods
            // and full-fat dairy at the guideline amounts. Carbohydrate grams aren't tracked.
            (fruit, grains) = (0.5, 0)
        }

        return PlateTargets(
            calories: calories,
            fruit: fruit,
            vegetables: veg,
            grains: grains,
            protein: protein,
            dairy: dairy,
            saturatedFat: ((Double(calories) * 0.1 / 9)).safeInt,
            // DGA 2025–2030: no added sugars are recommended, and no meal over 10 g; three meals' worth is the cap.
            addedSugar: 30,
            isPersonal: true
        )
    }

    /// Estimated Energy Requirement for adults 19 and older, National Academies, Dietary Reference Intakes for Energy
    /// (2023). Each activity level has its own equation, fitted to doubly labeled water measurements (#105):
    ///   men:   inactive     753.07 − 10.83·age + 6.50·cm + 14.10·kg
    ///          low active   581.47 − 10.83·age + 8.30·cm + 14.94·kg
    ///          active      1004.82 − 10.83·age + 6.52·cm + 15.91·kg
    ///          very active −517.88 − 10.83·age + 15.61·cm + 19.11·kg
    ///   women: inactive     584.90 − 7.01·age + 5.72·cm + 11.71·kg
    ///          low active   575.77 − 7.01·age + 6.60·cm + 12.14·kg
    ///          active       710.25 − 7.01·age + 6.54·cm + 12.34·kg
    ///          very active  511.83 − 7.01·age + 9.07·cm + 12.56·kg
    static func adultEnergy(age: Int, female: Bool, cm: Double, kg: Double, activity: Activity) -> Double? {
        let c: (Double, Double, Double, Double)  // intercept, age, height, weight
        switch (female, activity) {
        case (false, .lessThan30): c = (753.07, 10.83, 6.50, 14.10)
        case (false, .between30And60): c = (581.47, 10.83, 8.30, 14.94)
        case (false, .moreThan60): c = (1004.82, 10.83, 6.52, 15.91)
        case (false, .veryActive): c = (-517.88, 10.83, 15.61, 19.11)
        case (true, .lessThan30): c = (584.90, 7.01, 5.72, 11.71)
        case (true, .between30And60): c = (575.77, 7.01, 6.60, 12.14)
        case (true, .moreThan60): c = (710.25, 7.01, 6.54, 12.34)
        case (true, .veryActive): c = (511.83, 7.01, 9.07, 12.56)
        }
        let value = c.0 - c.1 * Double(age) + c.2 * cm + c.3 * kg
        return value.isFinite ? value : nil
    }

    /// Estimated Energy Requirement, IOM Dietary Reference Intakes (2005). Used for ages 3–18 (adults use 2023).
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

    /// 2005 DRI physical-activity coefficients for the 2005 equations: sedentary, low active, active, very active.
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
        case .moreThan60: return table[2]
        case .veryActive: return table[3]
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
