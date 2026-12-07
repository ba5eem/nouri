import SwiftUI
import UIKit

/// A short, warm moment after logging. Never a score; it simply shows what landed.
struct CelebrationView: View {
    let meal: Meal
    let foods: [LoggedFood]
    var pipEnabled: Bool
    var onUndo: () -> Void
    var onDone: () -> Void

    @State private var shown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var groups: [FoodGroup] {
        var seen: [FoodGroup] = []
        for g in foods.flatMap({ $0.nutrients.plateAmounts().map(\.0) }) where !seen.contains(g) { seen.append(g) }
        return seen
    }

    private var line: String {
        let names = groups.filter { $0 != .other }.map { $0.name.lowercased() }
        switch names.count {
        case 0: return "Added to your \(meal.name.lowercased())."
        case 1: return "A bit of \(names[0]) on the plate."
        default:
            return "\(names.dropLast().joined(separator: ", ").capitalizedFirst) and \(names.last!) on the plate."
        }
    }

    var body: some View {
        ZStack {
            RadialGradient(colors: [meal.color.opacity(0.85), meal.color.opacity(0.0)],
                           center: .center, startRadius: 20, endRadius: 420)
                .background(.ultraThinMaterial.opacity(0.6))
                .ignoresSafeArea()
                .onTapGesture(perform: onDone)

            VStack(spacing: Spacing.l) {
                if pipEnabled {
                    PipView(mood: .delighted, size: 96)
                        .scaleEffect(shown ? 1 : 0.4)
                }
                HStack(spacing: -8) {
                    ForEach(Array(groups.enumerated()), id: \.element) { index, group in
                        GroupShapeView(group: group, seed: UInt64(index + 2))
                            .frame(width: 54, height: 54)
                            .scaleEffect(shown ? 1 : 0.1)
                            .offset(y: shown ? 0 : -40)
                            .animation(reduceMotion ? Motion.effect : Motion.bouncy.delay(Double(index) * Motion.stagger * 2), value: shown)
                    }
                }
                VStack(spacing: Spacing.s) {
                    Text(meal.name)
                        .font(Typo.title)
                        .foregroundStyle(Palette.ink)
                    Text(line)
                        .font(Typo.body)
                        .foregroundStyle(Palette.ink2)
                        .multilineTextAlignment(.center)
                }
                HStack(spacing: Spacing.m) {
                    Button("Undo", action: onUndo)
                        .buttonStyle(SlabButtonStyle(fill: Palette.surface, slab: Palette.rim, foreground: Palette.ink, depth: 3))
                    Button("Lovely", action: onDone)
                        .buttonStyle(SlabButtonStyle())
                }
            }
            .padding(Spacing.xl)
            .opacity(shown ? 1 : 0)
        }
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        .onAppear {
            withAnimation(reduceMotion ? Motion.effect : Motion.bouncy) { shown = true }
        }
        .task { @MainActor in
            for (i, food) in foods.prefix(6).enumerated() {
                try? await Task.sleep(for: .milliseconds(90 * i))
                Haptics.drop(amount: food.nutrients.plateAmounts().map(\.1).max() ?? 0.5)
            }
            Haptics.success()
            UIAccessibility.post(notification: .announcement, argument: "\(meal.name) logged. \(line)")
            try? await Task.sleep(for: .seconds(4))
            guard !Task.isCancelled else { return }
            onDone()
        }
    }
}

extension String {
    var capitalizedFirst: String { self.prefix(1).uppercased() + String(self.dropFirst()) }
}
