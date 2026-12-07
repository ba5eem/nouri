import SwiftUI
import UIKit
import Observation

/// Product switches. Off means built but hidden, not deleted.
enum FeatureFlags {
    /// Me → Screens (hide Insights / Learn). The owner hid it for now (issue #8); flip to bring it back.
    static let screenToggles = false
}

/// Tracks whether the software keyboard is on screen.
@MainActor
@Observable
final class KeyboardObserver {
    static let shared = KeyboardObserver()
    private(set) var isVisible = false

    private init() {
        let center = NotificationCenter.default
        center.addObserver(forName: UIResponder.keyboardWillShowNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.isVisible = true }
        }
        center.addObserver(forName: UIResponder.keyboardWillHideNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.isVisible = false }
        }
    }
}

private struct KeyboardHideButton: ViewModifier {
    @State private var keyboard = KeyboardObserver.shared

    func body(content: Content) -> some View {
        content.safeAreaInset(edge: .bottom, spacing: 0) {
            if keyboard.isVisible {
                HStack {
                    Spacer()
                    Button {
                        Keyboard.hide()
                    } label: {
                        Label("Hide keyboard", systemImage: "keyboard.chevron.compact.down")
                            .font(Typo.callout.weight(.semibold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 14)
                            .frame(minHeight: 40)
                            .background(Capsule().fill(Palette.softBlack))
                    }
                    .accessibilityLabel("Hide keyboard")
                }
                .padding(.horizontal, Spacing.screen)
                .padding(.vertical, 6)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(Motion.snappy, value: keyboard.isVisible)
    }
}

extension View {
    /// Shows a "Hide keyboard" button just above the keyboard whenever it's open.
    func keyboardDoneButton() -> some View {
        modifier(KeyboardHideButton())
    }
}

enum Keyboard {
    static func hide() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }
}

/// A typed number field: no tapping a stepper 150 times.
/// Only finite values inside `range` reach the binding, so pasted text like "1e30" can't crash or be saved (#17).
struct NumberField: View {
    let title: String
    @Binding var value: Double?
    var unit: String = ""
    var allowsDecimal: Bool = true
    var prompt: String = "Not set"
    var range: ClosedRange<Double> = 0...100_000

    @State private var text = ""
    @State private var invalid = false
    @FocusState private var focused: Bool

    var body: some View {
        HStack {
            Text(title).foregroundStyle(Palette.ink)
            Spacer()
            TextField(prompt, text: $text)
                .keyboardType(allowsDecimal ? .decimalPad : .numberPad)
                .multilineTextAlignment(.trailing)
                .focused($focused)
                .frame(maxWidth: 110)
                .foregroundStyle(invalid ? Color(hex: 0xC66A00) : Palette.ink)
            if !unit.isEmpty {
                Text(unit).foregroundStyle(Palette.ink2)
            }
        }
        .onAppear { text = NumberField.format(value, decimal: allowsDecimal) }
        .onChange(of: value) { _, newValue in
            if !focused { text = NumberField.format(newValue, decimal: allowsDecimal) }
        }
        .onChange(of: text) { _, newText in
            switch NumberField.parse(newText, decimal: allowsDecimal, range: range) {
            case .empty: invalid = false; value = nil
            case .value(let number): invalid = false; value = number
            case .invalid: invalid = true
            }
        }
        .onChange(of: focused) { _, isFocused in
            // Leaving the field: show the last accepted value instead of rejected text.
            if !isFocused && invalid { invalid = false; text = NumberField.format(value, decimal: allowsDecimal) }
        }
        .accessibilityElement(children: .combine)
        .accessibilityHint(invalid ? "Enter a number from \(NumberField.format(range.lowerBound, decimal: allowsDecimal)) to \(NumberField.format(range.upperBound, decimal: allowsDecimal))" : "")
    }

    enum Parsed: Equatable { case empty, value(Double), invalid }

    /// Accepts "." or "," as the decimal mark; rejects NaN, infinity, exponents and anything outside `range`.
    static func parse(_ text: String, decimal: Bool, range: ClosedRange<Double>) -> Parsed {
        let cleaned = text.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")
        if cleaned.isEmpty { return .empty }
        let allowed = Set(decimal ? "0123456789." : "0123456789")
        guard cleaned.allSatisfy({ allowed.contains($0) }), cleaned.filter({ $0 == "." }).count <= 1,
              let number = Double(cleaned), number.isFinite, range.contains(number) else { return .invalid }
        return .value(decimal ? number : number.rounded())
    }

    static func format(_ value: Double?, decimal: Bool) -> String {
        guard let value, value.isFinite, abs(value) < 1e9 else { return "" }
        if !decimal || value.rounded() == value { return String(value.safeInt) }
        return String(format: "%.1f", value)
    }
}

extension Double {
    /// Int conversion that can't trap: NaN → 0, huge values clamp.
    var safeInt: Int {
        guard isFinite else { return 0 }
        return Int(Swift.min(Swift.max(rounded(), -1e15), 1e15))
    }
}

/// Gentle prompt shown while the profile is incomplete (default targets are in use).
struct ProfileBanner: View {
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: Spacing.m) {
                SoftShape(kind: .blossom, seed: 5).fill(Palette.blush).frame(width: 30, height: 30)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Finish your profile").font(Typo.headline).foregroundStyle(Palette.ink)
                    Text("For daily amounts that fit you. Until then, general amounts are used.")
                        .font(Typo.caption).foregroundStyle(Palette.ink2)
                        .multilineTextAlignment(.leading)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(Palette.ink2)
            }
            .padding(Spacing.m)
            .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Palette.surface))
        }
        .buttonStyle(PressDownStyle())
        .accessibilityHint("Opens your profile")
    }
}

extension String {
    /// "Egg, whole, fried" → "Egg, whole".
    var shortFoodName: String {
        let parts = split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
        return parts.prefix(2).joined(separator: ", ")
    }

    var capitalizedFirst: String { self.prefix(1).uppercased() + String(self.dropFirst()) }
}

extension Date {
    var isToday: Bool { Calendar.current.isDateInToday(self) }
}
