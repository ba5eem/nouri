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
        // DRI: 354 − 6.91·30 + 1.12·(9.36·60 + 726·1.65) = 146.7 + 1.12·1759.5 = 2117.3 (#16)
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
        // DRI: 662 − 9.53·40 + 1.0·(15.91·80 + 539.6·1.8) = 2524.9 → 2525; −500 = 2025 → 2200 row
        var p = profile(.male, age: 40, cm: 180, kg: 80, activity: .lessThan30)
        p.weightGoal = .lose
        let t = MyPlateCalculator.targets(for: p)
        XCTAssertEqual(t.calories, 2025)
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
        // DRI: 135.3 − 30.8·6 + 1.56·(10·20 + 934·1.15) + 20 = 1958.1
        XCTAssertEqual(MyPlateCalculator.targets(for: profile(.female, age: 6, cm: 115, kg: 20, activity: .moreThan60)).calories, 1958)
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
        // Independently computed from the IOM DRI (2005) EER equations.
        let fixtures: [(Sex, Int, Double, Double, Activity, Int)] = [
            (.female, 3, 96, 15, .between30And60, 1277),
            (.female, 8, 126, 25, .moreThan60, 2135),
            (.female, 9, 133, 29, .between30And60, 1660),
            (.male, 18, 175, 68, .moreThan60, 3821),   // 88.5 − 61.9·18 + 1.42·(26.7·68 + 903·1.75) + 25
            (.male, 19, 175, 68, .moreThan60, 3480)    // 662 − 9.53·19 + 1.48·(15.91·68 + 539.6·1.75)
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
}
