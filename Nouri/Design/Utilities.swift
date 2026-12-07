import SwiftUI
import UIKit

extension View {
    /// Adds a "hide keyboard" button above the keyboard. Use inside a NavigationStack.
    func keyboardDoneButton() -> some View {
        toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button {
                    UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                } label: {
                    Label("Hide keyboard", systemImage: "keyboard.chevron.compact.down")
                }
                .accessibilityLabel("Hide keyboard")
            }
        }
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
    var unit: String = ""
    var allowsDecimal: Bool = true
    var prompt: String = "Not set"

    @State private var text = ""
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
                .foregroundStyle(Palette.ink)
            if !unit.isEmpty {
                Text(unit).foregroundStyle(Palette.ink2)
            }
        }
        .onAppear { text = NumberField.format(value, decimal: allowsDecimal) }
        .onChange(of: value) { _, newValue in
            if !focused { text = NumberField.format(newValue, decimal: allowsDecimal) }
        }
        .onChange(of: text) { _, newText in
            let cleaned = newText.replacingOccurrences(of: ",", with: ".")
            if cleaned.isEmpty { value = nil } else if let number = Double(cleaned) { value = number }
        }
        .accessibilityElement(children: .combine)
    }

    static func format(_ value: Double?, decimal: Bool) -> String {
        guard let value else { return "" }
        if !decimal || value.rounded() == value { return String(Int(value.rounded())) }
        return String(format: "%.1f", value)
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
