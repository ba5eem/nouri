import SwiftUI
import UIKit

/// A short, warm moment after logging (#89). Never a score and never in the way: a small banner above the tab bar
/// shows what landed, with Undo, while the app stays usable underneath. Shapes and Pip's hop take at most 1.2 s;
/// the banner stays a few seconds more so Undo is easy to reach, then slips away.
struct CelebrationView: View {
    let meal: Meal
    let foods: [LoggedFood]
    var pipEnabled: Bool
    var onUndo: () -> Void
    var onDone: () -> Void

    /// How long Undo stays on screen.
    static let undoSeconds = 6.0

    @State private var shown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver

    private var groups: [FoodGroup] {
        var seen: [FoodGroup] = []
        for g in foods.flatMap({ $0.nutrients.plateAmounts().map(\.0) }) where !seen.contains(g) { seen.append(g) }
        return seen
    }

    static func line(for meal: Meal, groups: [FoodGroup]) -> String {
        let names = groups.filter { $0 != .other }.map { $0.name.lowercased() }
        switch names.count {
        case 0: return "Added to your \(meal.name.lowercased())."
        case 1: return "A bit of \(names[0]) on the plate."
        default:
            return "\(names.dropLast().joined(separator: ", ").capitalizedFirst) and \(names.last!) on the plate."
        }
    }

    var body: some View {
        VStack {
            Spacer(minLength: 0)
            banner
                .padding(.horizontal, Spacing.screen)
                .padding(.bottom, 96)  // above the floating tab bar
                .offset(y: shown || reduceMotion ? 0 : 40)
                .opacity(shown ? 1 : 0)
        }
        .onAppear {
            withAnimation(reduceMotion ? Motion.effect : Motion.bouncy) { shown = true }
        }
        .task { @MainActor in
            for (i, food) in foods.prefix(6).enumerated() {
                try? await Task.sleep(for: .milliseconds(90 * i))
                Haptics.drop(amount: food.nutrients.plateAmounts().map(\.1).max() ?? 0.5)
            }
            Haptics.success()
            UIAccessibility.post(notification: .announcement,
                                 argument: "\(meal.name) logged. \(Self.line(for: meal, groups: groups)) Undo is available.")
            // VoiceOver users get longer to reach Undo.
            try? await Task.sleep(for: .seconds(voiceOver ? Self.undoSeconds * 2 : Self.undoSeconds))
            guard !Task.isCancelled else { return }
            onDone()
        }
    }

    private var banner: some View {
        HStack(spacing: Spacing.m) {
            if pipEnabled {
                PipView(mood: .delighted, size: 40, cheer: shown ? 1 : 0, daydreams: false)
                    .accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: -6) {
                    ForEach(Array(groups.prefix(5).enumerated()), id: \.element) { index, group in
                        GroupShapeView(group: group, seed: UInt64(index + 2))
                            .frame(width: 22, height: 22)
                            .scaleEffect(shown ? 1 : 0.1)
                            .animation(reduceMotion ? Motion.effect : Motion.bouncy.delay(Double(index) * Motion.stagger * 2), value: shown)
                    }
                }
                .accessibilityHidden(true)
                Text("\(meal.name) logged").font(Typo.headline).foregroundStyle(Palette.ink)
                Text(Self.line(for: meal, groups: groups))
                    .font(Typo.caption).foregroundStyle(Palette.ink2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityElement(children: .combine)
            Spacer(minLength: 0)
            Button("Undo", action: onUndo)
                .font(Typo.callout.weight(.bold))
                .buttonStyle(SlabButtonStyle(fill: Palette.surface, slab: Palette.rim, foreground: Palette.ink, depth: 3))
                .fixedSize()
                .accessibilityHint("Removes what was just added to \(meal.name.lowercased())")
            Button(action: onDone) {
                Image(systemName: "xmark").font(.footnote.weight(.bold)).frame(width: 32, height: 44)
            }
            .foregroundStyle(Palette.ink2)
            .accessibilityLabel("Dismiss")
        }
        .padding(Spacing.m)
        .background(
            // Opaque, so the screen underneath doesn't show through the text (#102).
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(Palette.canvas)
                .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(meal.color.opacity(0.95)))
                .shadow(color: .black.opacity(0.12), radius: 10, y: 4)
        )
    }
}
