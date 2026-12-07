import Foundation

enum NumberInput {
    static func parse(_ text: String, in range: ClosedRange<Double>, allowsDecimal: Bool) -> Double? {
        let numberText = text.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: ",", with: ".")
        let allowedCharacters = allowsDecimal ? "0123456789." : "0123456789"
        guard numberText.allSatisfy({ allowedCharacters.contains($0) }),
              let value = Double(numberText), value.isFinite, range.contains(value) else { return nil }
        return value
    }

    static func editText(_ value: Double?, allowsDecimal: Bool) -> String {
        guard let value, value.isFinite else { return "" }
        if !allowsDecimal || value.rounded() == value {
            return Int(exactly: value.rounded()).map(String.init) ?? ""
        }
        return String(format: "%.1f", value)
    }
}

extension Double {
    func integerText(rounding rule: FloatingPointRoundingRule = .toNearestOrAwayFromZero) -> String {
        Int(exactly: rounded(rule)).map(String.init) ?? "—"
    }
}
