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
    /// Optional shared focus, so a screen can offer Next between fields (#104).
    var focusID: String? = nil
    var sharedFocus: FocusState<String?>.Binding? = nil

    @State private var text = ""
    @State private var invalid = false
    @FocusState private var localFocus: Bool

    private var focused: Bool {
        if let sharedFocus, let focusID { return sharedFocus.wrappedValue == focusID }
        return localFocus
    }

    @ViewBuilder private func focusable(_ field: some View) -> some View {
        if let sharedFocus, let focusID {
            field.focused(sharedFocus, equals: focusID)
        } else {
            field.focused($localFocus)
        }
    }

    var body: some View {
        HStack {
            Text(title).foregroundStyle(Palette.ink)
            Spacer()
            focusable(TextField(prompt, text: $text)
                .keyboardType(allowsDecimal ? .decimalPad : .numberPad)
                .multilineTextAlignment(.trailing))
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
            if isFocused {
                // A shown 0 is a stand-in, not something to type after: clear it, and select anything else so
                // typing replaces it (#104).
                if value == 0 { text = "" }
                DispatchQueue.main.async {
                    UIApplication.shared.sendAction(#selector(UIResponder.selectAll(_:)), to: nil, from: nil, for: nil)
                }
            } else if invalid {
                // Leaving the field: show the last accepted value instead of rejected text.
                invalid = false
                text = NumberField.format(value, decimal: allowsDecimal)
            } else if text.isEmpty {
                text = NumberField.format(value, decimal: allowsDecimal)
            }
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
    /// One line, for Today, so it doesn't push the plate down (#134). The explanation stays for VoiceOver.
    var compact = false

    private let detail = "For daily amounts that fit you. Until then, general amounts are used."

    var body: some View {
        Button(action: action) {
            if compact {
                HStack(spacing: Spacing.s) {
                    SoftShape(kind: .blossom, seed: 5).fill(Palette.blush).frame(width: 20, height: 20)
                    Text("Finish your profile").font(Typo.callout.weight(.semibold)).foregroundStyle(Palette.ink)
                    Image(systemName: "chevron.right").font(.caption.weight(.bold)).foregroundStyle(Palette.ink2)
                }
                .padding(.horizontal, 14)
                .frame(minHeight: 44)
                .background(Capsule().fill(Palette.surface))
                .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                HStack(spacing: Spacing.m) {
                    SoftShape(kind: .blossom, seed: 5).fill(Palette.blush).frame(width: 30, height: 30)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Finish your profile").font(Typo.headline).foregroundStyle(Palette.ink)
                        Text(detail)
                            .font(Typo.caption).foregroundStyle(Palette.ink2)
                            .multilineTextAlignment(.leading)
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(Palette.ink2)
                }
                .padding(Spacing.m)
                .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Palette.surface))
            }
        }
        .buttonStyle(PressDownStyle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Finish your profile")
        .accessibilityValue(detail)
        .accessibilityHint("Opens your profile")
        .accessibilityAddTraits(.isButton)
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

/// Nudges a floating bubble sideways so it stays on screen (issue #51).
enum ScreenClamp {
    static let margin: CGFloat = 12

    @MainActor static var screenWidth: CGFloat {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        return scenes.first(where: { $0.activationState == .foregroundActive })?.screen.bounds.width
            ?? scenes.first?.screen.bounds.width ?? 390
    }

    /// How far to move a view centered at `midX` with `width` so it fits between the margins.
    static func shift(midX: CGFloat, width: CGFloat, screenWidth: CGFloat, margin: CGFloat = margin) -> CGFloat {
        let minX = midX - width / 2
        let maxX = midX + width / 2
        if width + 2 * margin >= screenWidth { return screenWidth / 2 - midX }
        if minX < margin { return margin - minX }
        if maxX > screenWidth - margin { return screenWidth - margin - maxX }
        return 0
    }
}

extension View {
    /// Moves this view by `shift` and keeps `shift` updated so the view stays on screen.
    /// Measured outside the offset, so the shift never feeds back into itself.
    func keepOnScreen(_ shift: Binding<CGFloat>) -> some View {
        offset(x: shift.wrappedValue)
            .background(
                GeometryReader { g in
                    Color.clear
                        .onAppear {
                            shift.wrappedValue = ScreenClamp.shift(midX: g.frame(in: .global).midX, width: g.size.width,
                                                                   screenWidth: ScreenClamp.screenWidth)
                        }
                        .onChange(of: g.frame(in: .global).midX) { _, x in
                            shift.wrappedValue = ScreenClamp.shift(midX: x, width: g.size.width,
                                                                   screenWidth: ScreenClamp.screenWidth)
                        }
                }
            )
    }
}

/// Screens without a navigation bar (Today, Insights) scroll under the clock and battery. This paints the canvas
/// behind the status bar so scrolled cards don't collide with it (#99).
struct StatusBarBackdrop: ViewModifier {
    func body(content: Content) -> some View {
        content.overlay(alignment: .top) {
            Color.clear
                .frame(height: 0)
                .background(Palette.canvas.ignoresSafeArea(edges: .top))
                .accessibilityHidden(true)
                .allowsHitTesting(false)
        }
    }
}

extension View {
    func statusBarBackdrop() -> some View { modifier(StatusBarBackdrop()) }
}
