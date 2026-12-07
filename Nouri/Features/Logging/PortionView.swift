import SwiftUI

/// Pick how much: a household portion and a count in half steps, with a size comparison.
struct PortionView: View {
    @Environment(\.dismiss) private var dismiss
    let food: Food
    @State var portion: Portion
    @State var quantity: Double
    let meal: Meal
    var onDone: (Portion, Double) -> Void

    private var nutrients: Nutrients { food.per100g.scaled(portion.grams * quantity / 100) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.l) {
                    HStack(alignment: .top, spacing: Spacing.m) {
                        preview
                        VStack(alignment: .leading, spacing: 4) {
                            Text(food.name)
                                .font(Typo.title2)
                                .foregroundStyle(Palette.ink)
                            Text(food.group.name)
                                .font(Typo.callout.weight(.semibold))
                                .foregroundStyle(food.group.swatch.ink)
                            if let hint = food.sizeHint {
                                Text("A portion is \(hint).")
                                    .font(Typo.callout)
                                    .foregroundStyle(Palette.ink2)
                            }
                        }
                    }

                    if food.portions.count > 1 {
                        SectionLabel(text: "Portion")
                        FlowLayout(spacing: Spacing.s) {
                            ForEach(food.portions) { p in
                                Button(p.label) {
                                    Haptics.tick()
                                    withAnimation(Motion.snappy) { portion = p }
                                }
                                .buttonStyle(ChipStyle(selected: p == portion, tint: meal.color, ink: meal.ink))
                                .accessibilityAddTraits(p == portion ? .isSelected : [])
                            }
                        }
                    } else {
                        Text(portion.label).font(Typo.headline).foregroundStyle(Palette.ink)
                    }

                    SectionLabel(text: "How many")
                    HStack(spacing: Spacing.l) {
                        stepButton("minus", label: "Less") { quantity = max(0.5, quantity - 0.5) }
                            .disabled(quantity <= 0.5)
                        Text(Fractions.format(quantity))
                            .font(Typo.display(44, relativeTo: .largeTitle))
                            .foregroundStyle(Palette.ink)
                            .frame(minWidth: 80)
                            .contentTransition(.numericText(value: quantity))
                            .accessibilityHidden(true)
                        stepButton("plus", label: "More") { quantity = min(20, quantity + 0.5) }
                    }
                    .frame(maxWidth: .infinity)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Amount")
                    .accessibilityValue("\(Fractions.format(quantity)) × \(portion.label)")
                    .accessibilityAdjustableAction { direction in
                        switch direction {
                        case .increment: quantity = min(20, quantity + 0.5)
                        case .decrement: quantity = max(0.5, quantity - 0.5)
                        @unknown default: break
                        }
                    }

                    groupsSummary
                }
                .padding(Spacing.screen)
            }
            .background(Palette.canvas)
            .safeAreaInset(edge: .bottom) {
                Button {
                    onDone(portion, quantity)
                    dismiss()
                } label: {
                    Text("Add to basket").frame(maxWidth: .infinity)
                }
                .buttonStyle(SlabButtonStyle())
                .padding(Spacing.screen)
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            }
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private var preview: some View {
        let amounts = nutrients.plateAmounts()
        let biggest = amounts.map(\.1).max() ?? 0.5
        return ZStack {
            Circle().fill(Palette.surface)
            GroupShapeView(group: food.group, seed: UInt64(food.id))
                .frame(width: 30 + 50 * sqrt(min(1.6, max(0.18, biggest))))
                .animation(Motion.bouncy, value: biggest)
        }
        .frame(width: 104, height: 104)
    }

    private var groupsSummary: some View {
        let amounts = nutrients.plateAmounts().filter { $0.0 != .other }
        return Group {
            if !amounts.isEmpty {
                VStack(alignment: .leading, spacing: Spacing.s) {
                    SectionLabel(text: "Adds to your plate")
                    ForEach(amounts, id: \.0) { group, amount in
                        let shown = (group == .grains || group == .protein) ? amount * 2 : amount
                        HStack {
                            SoftShape(kind: group.shape, seed: 3).fill(group.swatch.fill).frame(width: 18, height: 18)
                            Text(group.name).font(Typo.body).foregroundStyle(Palette.ink)
                            Spacer()
                            Text("\(shown.formatted(.number.precision(.fractionLength(0...1)))) \(group.unit)")
                                .font(Typo.body.monospacedDigit()).foregroundStyle(Palette.ink2)
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
            }
        }
    }

    private func stepButton(_ icon: String, label: String, action: @escaping () -> Void) -> some View {
        Button {
            Haptics.tick()
            withAnimation(Motion.snappy) { action() }
        } label: {
            Image(systemName: icon)
                .font(.title2.weight(.bold))
                .frame(width: 56, height: 56)
        }
        .buttonStyle(SlabButtonStyle(fill: meal.color, slab: meal.ink.opacity(0.4), foreground: meal.ink, depth: 4))
        .accessibilityLabel(label)
    }
}
