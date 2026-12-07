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
struct NumberField: View {
    let title: String
    @Binding var value: Double?
    let range: ClosedRange<Double>
    var unit: String = ""
    var allowsDecimal: Bool = true
    var prompt: String = "Not set"
    var onValidationChange: (Bool) -> Void = { _ in }

    @State private var text = ""
    @State private var isInvalid = false
    @FocusState private var focused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(title).foregroundStyle(Palette.ink)
                Spacer()
                TextField(prompt, text: Binding(get: { text }, set: updateText))
                    .keyboardType(allowsDecimal ? .decimalPad : .numberPad)
                    .multilineTextAlignment(.trailing)
                    .focused($focused)
                    .frame(maxWidth: 110)
                    .foregroundStyle(Palette.ink)
                if !unit.isEmpty {
                    Text(unit).foregroundStyle(Palette.ink2)
                }
            }
            if isInvalid {
                let minimum = range.lowerBound.formatted()
                let maximum = range.upperBound.formatted()
                Text(allowsDecimal
                     ? "Enter a number from \(minimum) to \(maximum)."
                     : "Enter a whole number from \(minimum) to \(maximum).")
                    .font(Typo.caption)
                    .foregroundStyle(Palette.ink2)
            }
        }
        .onAppear { showValue(value) }
        .onChange(of: value) { _, newValue in
            if !focused { showValue(newValue) }
        }
        .accessibilityElement(children: .combine)
    }

    private func updateText(_ newText: String) {
        text = newText
        if newText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            setInvalid(false)
            value = nil
        } else if let number = NumberInput.parse(newText, in: range, allowsDecimal: allowsDecimal) {
            setInvalid(false)
            value = number
        } else {
            setInvalid(true)
        }
    }

    private func showValue(_ number: Double?) {
        text = NumberInput.editText(number, allowsDecimal: allowsDecimal)
        setInvalid(number.map { !range.contains($0) } ?? false)
    }

    private func setInvalid(_ invalid: Bool) {
        isInvalid = invalid
        onValidationChange(!invalid)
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
