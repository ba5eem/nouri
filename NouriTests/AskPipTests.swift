import XCTest
@testable import Nouri

/// Ask Pip (#76) and Pip personalities (#77).
final class AskPipTests: XCTestCase {
    private let targets = PlateTargets.fallback  // vegetables 2, fruit 1.5, protein 5

    func testVeggiesTone() {
        let none = AskPip.answer(.vegetables, total: .zero, targets: targets, character: .puff)
        XCTAssertEqual(none.tone, .open)
        XCTAssertTrue(none.text.hasPrefix("Ooh, ideas!"))
        XCTAssertTrue(none.detail.contains("0 of 2"), none.detail)

        let some = AskPip.answer(.vegetables, total: Nutrients(vegetables: 1), targets: targets, character: .pebble)
        XCTAssertEqual(some.tone, .partway)
        XCTAssertTrue(some.text.hasPrefix("Steady progress."))

        let plenty = AskPip.answer(.vegetables, total: Nutrients(vegetables: 2.5), targets: targets, character: .heart)
        XCTAssertEqual(plenty.tone, .plenty)
    }

    func testRoundOutSuggestsTheGroupWithMostRoom() {
        let total = Nutrients(fruit: 1.5, vegetables: 2, grains: 5, protein: 1, dairy: 3)
        let answer = AskPip.answer(.roundOut, total: total, targets: targets, character: .blossom)
        XCTAssertEqual(answer.group, .protein)
        XCTAssertTrue(answer.text.contains("protein"), answer.text)
    }

    func testRoundOutWhenEverythingShowedUp() {
        let total = Nutrients(fruit: 2, vegetables: 3, grains: 6, protein: 6, dairy: 3)
        let answer = AskPip.answer(.roundOut, total: total, targets: targets, character: .puff)
        XCTAssertEqual(answer.tone, .plenty)
        XCTAssertNil(answer.group)
    }

    func testNeverGuilty() {
        let words = ["missing", "failed", "bad", "should", "only", "not enough", "behind"]
        for character in PipCharacter.allCases {
            for question in AskPip.Question.allCases {
                for total in [Nutrients.zero, Nutrients(vegetables: 1), Nutrients(fruit: 3, vegetables: 3, grains: 6, protein: 6, dairy: 3)] {
                    for seed in 0..<5 {
                        let text = AskPip.answer(question, total: total, targets: targets, character: character, seed: seed).text.lowercased()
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
}
