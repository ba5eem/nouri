import XCTest
@testable import Nouri

final class NumberInputTests: XCTestCase {
    func testWholeNumberInputRejectsInvalidTextAndAcceptsBounds() {
        for text in ["NaN", "inf", "-12", "1e30", "999999999999999999999", "13.5", "131", "0", ""] {
            XCTAssertNil(NumberInput.parse(text, in: 1...130, allowsDecimal: false), text)
        }
        XCTAssertEqual(NumberInput.parse(" 1 ", in: 1...130, allowsDecimal: false), 1)
        XCTAssertEqual(NumberInput.parse("130", in: 1...130, allowsDecimal: false), 130)
        XCTAssertEqual(NumberInput.parse("0", in: 0...11, allowsDecimal: false), 0)
    }

    func testDecimalInputAcceptsBothDecimalSeparators() {
        XCTAssertEqual(NumberInput.parse("70,5", in: 0.1...1000, allowsDecimal: true), 70.5)
        XCTAssertEqual(NumberInput.parse("70.5", in: 0.1...1000, allowsDecimal: true), 70.5)
        XCTAssertNil(NumberInput.parse("70,5.0", in: 0.1...1000, allowsDecimal: true))
    }

    func testLegacyInvalidNumbersCanBeDisplayedSafely() {
        for value in [Double.nan, .infinity, -Double.infinity, 1e30] {
            XCTAssertEqual(NumberInput.editText(value, allowsDecimal: false), "")
            XCTAssertEqual(value.integerText(), "—")
        }
        XCTAssertEqual(12.7.integerText(), "13")
        XCTAssertEqual(12.7.integerText(rounding: .towardZero), "12")
    }
}
