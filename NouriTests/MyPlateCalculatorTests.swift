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

    func testOutOfRangeSavedValuesUseDefaults() {
        XCTAssertEqual(MyPlateCalculator.targets(for: profile(.female, age: .max, cm: 165, kg: 60)), .fallback)
        XCTAssertEqual(MyPlateCalculator.targets(for: profile(.female, age: 30, cm: 1e30, kg: 60)), .fallback)
        XCTAssertEqual(MyPlateCalculator.targets(for: profile(.female, age: 30, cm: 165, kg: .infinity)), .fallback)
    }

    func testAdultFemaleLowActive() {
        // EER = 354 − 6.91·30 + 1.12·(9.36·60 + 726·1.65) = 2117.34
        let t = MyPlateCalculator.targets(for: profile(.female, age: 30, cm: 165, kg: 60))
        XCTAssertEqual(t.calories, 2117)
        XCTAssertEqual(t.fruit, 2)
        XCTAssertEqual(t.vegetables, 3)
        XCTAssertEqual(t.grains, 7)
        XCTAssertEqual(t.protein, 6)
        XCTAssertEqual(t.dairy, 3)
        XCTAssertEqual(t.saturatedFat, 24)
        XCTAssertEqual(t.addedSugar, 53)
        XCTAssertTrue(t.isPersonal)
    }

    func testAdultMaleSedentaryLosingWeight() {
        // EER = 662 − 9.53·40 + 15.91·80 + 540·1.8 = 2525.6 → 2526; −500 = 2026 → 2200 row
        var p = profile(.male, age: 40, cm: 180, kg: 80, activity: .lessThan30)
        p.weightGoal = .lose
        let t = MyPlateCalculator.targets(for: p)
        XCTAssertEqual(t.calories, 2026)
        XCTAssertEqual(t.grains, 7)
    }

    func testPregnancyThirdTrimester() {
        var p = profile(.female, age: 30, cm: 165, kg: 60)
        p.lifeStage = .pregnant
        p.trimester = .third
        XCTAssertEqual(MyPlateCalculator.targets(for: p).calories, 2117 + 452)
    }

    func testBreastfeedingSecondHalf() {
        var p = profile(.female, age: 30, cm: 165, kg: 60)
        p.lifeStage = .breastfeeding
        p.breastfeedingStage = .second6months
        XCTAssertEqual(MyPlateCalculator.targets(for: p).calories, 2117 + 400)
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
        let fixtures: [(Sex, Int, Double, Double, Activity, Int)] = [
            (.female, 3, 96, 15, .between30And60, 1277),
            (.female, 8, 126, 25, .moreThan60, 2135),
            (.female, 9, 133, 29, .between30And60, 1660),
            (.male, 18, 175, 68, .moreThan60, 2278),
            (.male, 19, 175, 68, .moreThan60, 3481)
        ]
        for (sex, age, cm, kg, activity, calories) in fixtures {
            let settings = profile(sex, age: age, cm: cm, kg: kg, activity: activity)
            XCTAssertEqual(MyPlateCalculator.targets(for: settings).calories, calories, "Age \(age)")
        }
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

    func testChildDairy() {
        let t = MyPlateCalculator.targets(for: profile(.male, age: 6, cm: 115, kg: 21))
        XCTAssertEqual(t.dairy, 2.5)
        XCTAssertEqual(t.calories, 1026)
    }
}
