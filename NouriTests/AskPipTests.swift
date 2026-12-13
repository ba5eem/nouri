import XCTest
@testable import Nouri

/// Ask Pip (#76, #87) and Pip personalities (#77).
final class AskPipTests: XCTestCase {
    private let targets = PlateTargets.fallback  // vegetables 3, fruit 2, protein 5.5 (DGA 2025–2030, 2,000 kcal)

    private func foods(_ n: Nutrients, meals: [Meal] = [.lunch]) -> DayEvidence {
        DayEvidence(kind: .foods, total: n, foodCount: 2, mealsWithFoods: meals)
    }

    func testVeggiesTone() {
        let little = AskPip.answer(.vegetables, day: foods(Nutrients(fruit: 1)), targets: targets, character: .puff)
        XCTAssertEqual(little.tone, .open)
        XCTAssertTrue(PipCharacter.puff.openers(.open).contains { little.text.hasPrefix($0) }, little.text)
        XCTAssertTrue(little.detail.contains("0 of 3 cup-equivalents"), little.detail)
        XCTAssertTrue(little.detail.contains("lunch"), little.detail)

        let some = AskPip.answer(.vegetables, day: foods(Nutrients(vegetables: 1.5)), targets: targets, character: .pebble)
        XCTAssertEqual(some.tone, .partway)
        XCTAssertTrue(PipCharacter.pebble.openers(.partway).contains { some.text.hasPrefix($0) }, some.text)

        let plenty = AskPip.answer(.vegetables, day: foods(Nutrients(vegetables: 3)), targets: targets, character: .heart)
        XCTAssertEqual(plenty.tone, .plenty)
        XCTAssertTrue(plenty.text.contains("recorded"), plenty.text)
    }

    func testNoAmountsMeansNoClaims() {
        let empty = AskPip.answer(.roundOut, day: DayEvidence(kind: .nothing), targets: targets, character: .puff)
        XCTAssertTrue(empty.text.contains("Nothing recorded today"), empty.text)
        let photo = AskPip.answer(.fruit, day: DayEvidence(kind: .noAmounts, slotsWithoutAmounts: 1), targets: targets, character: .blossom)
        XCTAssertTrue(photo.text.contains("photo or note"), photo.text)
        XCTAssertFalse(photo.text.contains("Nothing recorded"), "a photo-only day isn't an empty day (#87)")
        XCTAssertEqual(photo.tone, .open)
        let skipped = AskPip.answer(.protein, day: DayEvidence(kind: .skippedOnly, skippedSlots: 1), targets: targets, character: .heart)
        XCTAssertTrue(skipped.text.contains("No foods recorded"), skipped.text)
    }

    func testProteinUnitsAreSpelledOut() {
        let answer = AskPip.answer(.protein, day: foods(Nutrients(protein: 2)), targets: targets, character: .pebble)
        XCTAssertTrue(answer.detail.contains("ounce-equivalents of protein foods (not grams of protein)"), answer.detail)
        XCTAssertEqual(AskPip.Question.protein.text, "Protein foods?")
    }

    func testTargetBasisIsNamed() {
        let general = AskPip.answer(.fruit, day: foods(Nutrients(fruit: 1)), targets: targets, character: .puff)
        XCTAssertTrue(general.detail.contains("general daily amounts"), general.detail)
        var mine = targets
        mine.isPersonal = true
        let personal = AskPip.answer(.fruit, day: foods(Nutrients(fruit: 1)), targets: mine, character: .puff)
        XCTAssertTrue(personal.detail.contains("your daily amounts"), personal.detail)
    }

    func testPhotoOnlySlotsAreMentionedButNotCounted() {
        var day = foods(Nutrients(fruit: 1))
        day.slotsWithoutAmounts = 1
        let answer = AskPip.answer(.fruit, day: day, targets: targets, character: .puff)
        XCTAssertTrue(answer.detail.contains("aren’t counted"), answer.detail)
    }

    func testRoundOutSuggestsTheGroupWithMostRoom() {
        let total = Nutrients(fruit: 1.5, vegetables: 2, grains: 5, protein: 1, dairy: 3)
        let answer = AskPip.answer(.roundOut, day: foods(total), targets: targets, character: .blossom)
        XCTAssertEqual(answer.group, .protein)
        XCTAssertTrue(answer.text.contains("protein"), answer.text)
    }

    func testRoundOutWhenEverythingShowedUp() {
        let total = Nutrients(fruit: 2, vegetables: 3, grains: 6, protein: 6, dairy: 3)
        let answer = AskPip.answer(.roundOut, day: foods(total), targets: targets, character: .puff)
        XCTAssertEqual(answer.tone, .plenty)
        XCTAssertNil(answer.group)
    }

    func testNeverGuilty() {
        let words = ["missing", "failed", "bad", "should", "not enough", "behind", "only ate"]
        let days: [DayEvidence] = [DayEvidence(kind: .nothing), DayEvidence(kind: .noAmounts, slotsWithoutAmounts: 2),
                                   DayEvidence(kind: .skippedOnly, skippedSlots: 1), foods(Nutrients(vegetables: 1)),
                                   foods(Nutrients(fruit: 3, vegetables: 3, grains: 6, protein: 6, dairy: 3))]
        for character in PipCharacter.allCases {
            for question in AskPip.Question.allCases {
                for day in days {
                    for seed in 0..<5 {
                        let text = AskPip.answer(question, day: day, targets: targets, character: character, seed: seed).text.lowercased()
                        for word in words { XCTAssertFalse(text.contains(word), "\(character) \(question): \(text)") }
                    }
                }
            }
        }
    }

    func testEachCharacterHasItsOwnVoice() {
        let all = PipCharacter.allCases
        for character in all {
            XCTAssertFalse(character.tapLines.isEmpty)
            XCTAssertFalse(character.sleepyLines.isEmpty)
            XCTAssertFalse(character.personality.isEmpty)
        }
        XCTAssertEqual(Set(all.map(\.personality)).count, all.count)
        XCTAssertEqual(Set(all.map { $0.opener(.plenty) }).count, all.count)
    }

    func testOpenersVaryAndNeverStartWithOoh() {
        for character in PipCharacter.allCases {
            for tone in [AskPip.Tone.plenty, .partway, .open] {
                let list = character.openers(tone)
                XCTAssertGreaterThanOrEqual(Set(list).count, 4, "\(character) \(tone)")
                XCTAssertFalse(list.contains { $0.lowercased().hasPrefix("ooh") }, "\(character) \(tone)")
            }
        }
        let day = foods(Nutrients(vegetables: 1))
        let texts = Set((0..<8).map { AskPip.answer(.vegetables, day: day, targets: targets, character: .puff, seed: $0).text })
        XCTAssertGreaterThan(texts.count, 1, "asking again shouldn't repeat word for word")
    }

    func testSevenQuestions() {
        XCTAssertEqual(AskPip.Question.allCases.count, 7)
        let grains = AskPip.answer(.grains, day: foods(Nutrients(grains: 1)), targets: targets, character: .heart)
        XCTAssertEqual(grains.group, .grains)
        let dairy = AskPip.answer(.dairy, day: foods(Nutrients(dairy: 3)), targets: targets, character: .heart)
        XCTAssertEqual(dairy.tone, .plenty)
    }

    func testColorfulCountsGroups() {
        let three = AskPip.answer(.colorful, day: foods(Nutrients(fruit: 1, vegetables: 1, grains: 1)), targets: targets, character: .blossom)
        XCTAssertEqual(three.tone, .partway)
        XCTAssertTrue(three.text.contains("3 of 5 food groups"), three.text)
        let all = AskPip.answer(.colorful, day: foods(Nutrients(fruit: 1, vegetables: 1, grains: 1, protein: 1, dairy: 1)),
                                targets: targets, character: .blossom)
        XCTAssertEqual(all.tone, .plenty)
        XCTAssertTrue(all.text.contains("rainbow"), all.text)
    }

    // #140: paleo leaves out grains and dairy, keto leaves out grains.
    private var paleo: PlateTargets { var t = targets; t.grains = 0; t.dairy = 0; return t }
    private var keto: PlateTargets { var t = targets; t.grains = 0; t.fruit = 0.5; return t }

    func testLeftOutGroupGetsNoIdeaEvenOnAnEmptyDay() {
        for day in [DayEvidence(kind: .nothing), foods(Nutrients(vegetables: 1))] {
            let answer = AskPip.answer(.grains, day: day, targets: keto, character: .puff)
            XCTAssertTrue(answer.text.contains("leaves out"), answer.text)
            XCTAssertFalse(answer.text.contains("How about"), answer.text)
        }
    }

    func testRoundOutStaysInsideThePattern() {
        for day in [DayEvidence(kind: .nothing), foods(Nutrients(fruit: 2, vegetables: 1)),
                    foods(Nutrients(fruit: 2, vegetables: 5, protein: 7))] {
            let answer = AskPip.answer(.roundOut, day: day, targets: paleo, character: .blossom, seed: 3)
            XCTAssertNotEqual(answer.group, .grains)
            XCTAssertNotEqual(answer.group, .dairy)
        }
        let met = AskPip.answer(.roundOut, day: foods(Nutrients(fruit: 2, vegetables: 5, protein: 7)),
                                targets: paleo, character: .blossom)
        XCTAssertEqual(met.tone, .plenty)
        XCTAssertTrue(met.text.contains("in your eating pattern"), met.text)
        let usual = AskPip.answer(.roundOut, day: foods(Nutrients(fruit: 2, vegetables: 3, grains: 6, protein: 6, dairy: 3)),
                                  targets: targets, character: .blossom)
        XCTAssertFalse(usual.text.contains("eating pattern"), usual.text)
    }

    func testColorfulCountsOnlyThePatternsGroups() {
        let empty = AskPip.answer(.colorful, day: foods(Nutrients()), targets: paleo, character: .puff)
        XCTAssertTrue(empty.text.contains("No food groups"), empty.text)
        let two = AskPip.answer(.colorful, day: foods(Nutrients(fruit: 1, vegetables: 1)), targets: paleo, character: .puff)
        XCTAssertTrue(two.text.contains("2 of 3 food groups"), two.text)
        XCTAssertTrue(two.text.contains("protein"), "the idea is for the missing protein foods: \(two.text)")
        let all = AskPip.answer(.colorful, day: foods(Nutrients(fruit: 1, vegetables: 1, protein: 1)), targets: paleo, character: .puff)
        XCTAssertEqual(all.tone, .plenty)
        XCTAssertTrue(all.text.contains("rainbow"), all.text)
        let ketoFour = AskPip.answer(.colorful, day: foods(Nutrients(fruit: 1, vegetables: 1, protein: 1, dairy: 1)),
                                     targets: keto, character: .puff)
        XCTAssertEqual(ketoFour.tone, .plenty, ketoFour.text)
        let usual = AskPip.answer(.colorful, day: foods(Nutrients(fruit: 1, vegetables: 1)), targets: targets, character: .puff)
        XCTAssertTrue(usual.text.contains("2 of 5 food groups"), usual.text)
    }
}
