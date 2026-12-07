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
        // EER = 354 − 6.91·30 + 9.36·60 + 726·1.65 = 1906.2; × 1.12 = 2135
        let t = MyPlateCalculator.targets(for: profile(.female, age: 30, cm: 165, kg: 60))
        XCTAssertEqual(t.calories, 2135)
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
        XCTAssertEqual(MyPlateCalculator.targets(for: p).calories, 2135 + 452)
    }

    func testBreastfeedingSecondHalf() {
        var p = profile(.female, age: 30, cm: 165, kg: 60)
        p.lifeStage = .breastfeeding
        p.breastfeedingStage = .second6months
        XCTAssertEqual(MyPlateCalculator.targets(for: p).calories, 2135 + 400)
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
    }
}
