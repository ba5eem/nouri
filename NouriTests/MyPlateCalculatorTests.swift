import XCTest
@testable import Nouri

final class MyPlateCalculatorTests: XCTestCase {
    private func profile(_ sex: Sex, age: Int, cm: Double, kg: Double, activity: Activity = .between30And60) -> Profile {
        var p = Profile()
        p.sex = sex
        p.age = age
        p.heightCm = cm
        p.weightKg = kg
        p.activity = activity
        return p
    }

    func testIncompleteProfileUsesDefaults() {
        XCTAssertEqual(MyPlateCalculator.targets(for: Profile()), .fallback)
    }

    func testUnderThreeUsesDefaults() {
        XCTAssertEqual(MyPlateCalculator.targets(for: profile(.female, age: 2, cm: 85, kg: 12)), .fallback)
    }

    func testAdultFemaleLowActive() {
        // DRI 2023, women low active: 575.77 − 7.01·30 + 6.60·165 + 12.14·60 = 2182.87 (#105)
        let t = MyPlateCalculator.targets(for: profile(.female, age: 30, cm: 165, kg: 60))
        XCTAssertEqual(t.calories, 2183)
        XCTAssertEqual(t.fruit, 2)
        XCTAssertEqual(t.vegetables, 3)
        XCTAssertEqual(t.grains, 7)
        XCTAssertEqual(t.protein, 6)
        XCTAssertEqual(t.dairy, 3)
        XCTAssertEqual(t.saturatedFat, 24)
        XCTAssertEqual(t.addedSugar, 55)
        XCTAssertTrue(t.isPersonal)
    }

    func testAdultMaleSedentaryLosingWeight() {
        // DRI 2023, men inactive: 753.07 − 10.83·40 + 6.50·180 + 14.10·80 = 2617.87 → 2618; −500 = 2118 → 2200 row
        var p = profile(.male, age: 40, cm: 180, kg: 80, activity: .lessThan30)
        p.weightGoal = .lose
        let t = MyPlateCalculator.targets(for: p)
        XCTAssertEqual(t.calories, 2118)
        XCTAssertEqual(t.grains, 7)
    }

    func testPregnancyThirdTrimester() {
        var p = profile(.female, age: 30, cm: 165, kg: 60)
        p.lifeStage = .pregnant
        p.trimester = .third
        XCTAssertEqual(MyPlateCalculator.targets(for: p).calories, 2183 + 452)
    }

    func testBreastfeedingSecondHalf() {
        var p = profile(.female, age: 30, cm: 165, kg: 60)
        p.lifeStage = .breastfeeding
        p.breastfeedingStage = .second6months
        XCTAssertEqual(MyPlateCalculator.targets(for: p).calories, 2183 + 400)
    }

    func testMediterraneanUsesTableA35() {
        var p = profile(.female, age: 30, cm: 165, kg: 60)
        p.plan = .mediterranean
        let t = MyPlateCalculator.targets(for: p)
        XCTAssertEqual(t.fruit, 2.5)
        XCTAssertEqual(t.protein, 7)
        XCTAssertEqual(t.dairy, 2)
    }

    func testFloorIsOneThousand() {
        var p = profile(.female, age: 80, cm: 140, kg: 35, activity: .lessThan30)
        p.weightGoal = .lose
        XCTAssertEqual(MyPlateCalculator.targets(for: p).calories, 1000)
    }

    func testTeenBoyUsesBoysEquation() {
        // DRI: 88.5 − 61.9·14 + 1.13·(26.7·55 + 903·1.65) + 25 = 2589.9
        XCTAssertEqual(MyPlateCalculator.targets(for: profile(.male, age: 14, cm: 165, kg: 55)).calories, 2590)
    }

    func testYoungGirlActive() {
        // DRI 2005: 135.3 − 30.8·6 + 1.31·(10·20 + 934·1.15) + 20 = 1639.6 (active)
        XCTAssertEqual(MyPlateCalculator.targets(for: profile(.female, age: 6, cm: 115, kg: 20, activity: .moreThan60)).calories, 1640)
        // 135.3 − 30.8·6 + 1.56·(10·20 + 934·1.15) + 20 = 1958.1 (very active)
        XCTAssertEqual(MyPlateCalculator.targets(for: profile(.female, age: 6, cm: 115, kg: 20, activity: .veryActive)).calories, 1958)
    }

    func testPregnancyIgnoredForMaleProfile() {
        // A saved profile that switched to male keeps no hidden pregnancy adjustment (#35).
        var p = profile(.male, age: 30, cm: 165, kg: 60)
        p.lifeStage = .pregnant
        p.trimester = .third
        var plain = p
        plain.lifeStage = .none
        XCTAssertEqual(MyPlateCalculator.targets(for: p), MyPlateCalculator.targets(for: plain))
    }

    func testOutOfRangeValuesUseDefaults() {
        XCTAssertEqual(MyPlateCalculator.targets(for: profile(.female, age: 30, cm: 165, kg: 1e30)), .fallback)
        XCTAssertEqual(MyPlateCalculator.targets(for: profile(.female, age: 500, cm: 165, kg: 60)), .fallback)
        XCTAssertEqual(MyPlateCalculator.targets(for: profile(.female, age: 30, cm: .nan, kg: 60)), .fallback)
    }

    func testLifeStageAdjustmentsApplyOnlyWhenEligible() {
        var p = profile(.female, age: 30, cm: 165, kg: 60)
        p.lifeStage = .pregnant
        p.trimester = .third
        p.sex = .male
        let expected = MyPlateCalculator.targets(for: profile(.male, age: 30, cm: 165, kg: 60))
        XCTAssertEqual(MyPlateCalculator.targets(for: p), expected)
        p.lifeStage = .breastfeeding
        XCTAssertEqual(MyPlateCalculator.targets(for: p), expected)
    }

    func testReferenceValuesAtAgeBoundaries() {
        // Ages 3–18 from the IOM DRI (2005) EER equations; 19 and up from the 2023 DRI equations.
        let fixtures: [(Sex, Int, Double, Double, Activity, Int)] = [
            (.female, 3, 96, 15, .between30And60, 1277),
            (.female, 8, 126, 25, .moreThan60, 1778),
            (.female, 9, 133, 29, .between30And60, 1660),
            (.male, 18, 175, 68, .moreThan60, 3278),   // 88.5 − 61.9·18 + 1.26·(26.7·68 + 903·1.75) + 25
            (.male, 18, 175, 68, .veryActive, 3821),   // same with 1.42
            (.male, 19, 175, 68, .moreThan60, 3022)    // 1004.82 − 10.83·19 + 6.52·175 + 15.91·68
        ]
        for (sex, age, cm, kg, activity, calories) in fixtures {
            let settings = profile(sex, age: age, cm: cm, kg: kg, activity: activity)
            XCTAssertEqual(MyPlateCalculator.targets(for: settings).calories, calories, "Age \(age)")
        }
    }

    func testChildDairy() {
        // 88.5 − 61.9·6 + 1.13·(26.7·21 + 903·1.15) + 20 = 1544.1
        let t = MyPlateCalculator.targets(for: profile(.male, age: 6, cm: 115, kg: 21))
        XCTAssertEqual(t.dairy, 2.5)
        XCTAssertEqual(t.calories, 1544)
    }

    func testTallHeavyActiveManFromReport() {
        // #105: male, 41, 6'3", 274 lb, active, losing. 2005 "very active" gave 4,219.
        var p = profile(.male, age: 41, cm: 190.5, kg: 274 / 2.20462, activity: .moreThan60)
        p.weightGoal = .lose
        XCTAssertEqual(MyPlateCalculator.targets(for: p).calories, 3280)
        p.activity = .between30And60
        XCTAssertEqual(MyPlateCalculator.targets(for: p).calories, 3075)
    }

    func testEveryAdultActivityLevelRises() {
        for sex in [Sex.female, .male] {
            let values = Activity.allCases.map {
                MyPlateCalculator.targets(for: profile(sex, age: 35, cm: 170, kg: 70, activity: $0)).calories
            }
            XCTAssertEqual(values, values.sorted(), "\(sex)")
            XCTAssertEqual(Set(values).count, 4)
        }
    }

    func testVegetarianUsesTableA34() {
        var p = profile(.female, age: 30, cm: 165, kg: 60)
        p.plan = .vegetarian
        let t = MyPlateCalculator.targets(for: p)  // 2,183 kcal → 2,200 row
        XCTAssertEqual(t.vegetables, 3)
        XCTAssertEqual(t.fruit, 2)
        XCTAssertEqual(t.grains, 7.5)
        XCTAssertEqual(t.protein, 3.5)
        XCTAssertEqual(t.dairy, 3)
    }
}
