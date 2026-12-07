import SwiftUI

/// Pick how much: a household portion times how many (in half steps), or typed grams.
/// Content only: present it inside a NavigationStack. The caller closes it in `onDone`.
struct PortionView: View {
    enum Mode: String, CaseIterable, Identifiable {
        case portion = "Portion", grams = "Grams"
        var id: String { rawValue }
    }

    let food: Food
    @State var portion: Portion
    @State var quantity: Double
    let meal: Meal
    var confirmTitle: String = "Add to basket"
    var onDone: (Portion, Double) -> Void

    @State private var mode: Mode = .portion
    @State private var grams: Double? = nil
    @State private var isGramsInputValid = true
    @Environment(\.dismiss) private var dismiss

    private let gramsRange: ClosedRange<Double> = 1...100_000

    private var chosenGrams: Double {
        mode == .grams ? (grams ?? 0) : portion.grams * quantity
    }

    private var nutrients: Nutrients { food.per100g.scaled(chosenGrams / 100) }

    var body: some View {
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

                Picker("Amount by", selection: $mode) {
                    ForEach(Mode.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)

                if mode == .portion {
                    portionPicker
                } else {
                    gramsField
                }

                groupsSummary
            }
            .padding(Spacing.screen)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Palette.canvas)
        .safeAreaInset(edge: .bottom) {
            Button {
                if mode == .grams {
                    guard let grams, isGramsInputValid, gramsRange.contains(grams) else { return }
                    onDone(Portion.gram, grams)
                } else {
                    onDone(portion, quantity)
                }
            } label: {
                Text(confirmTitle).frame(maxWidth: .infinity)
            }
            .buttonStyle(SlabButtonStyle())
            .disabled(mode == .grams && (!isGramsInputValid || !gramsRange.contains(grams ?? 0)))
            .padding(Spacing.screen)
            .background(Palette.canvas.opacity(0.95))
        }
        .navigationBarTitleDisplayMode(.inline)
        .keyboardDoneButton()
        .onChange(of: mode) { _, newMode in
            if newMode == .grams && grams == nil { grams = (portion.grams * quantity).rounded() }
        }
        .onAppear {
            if portion.label == Portion.gramsLabel {
                mode = .grams
                grams = quantity
                portion = food.defaultPortion
                quantity = 1
            }
        }
    }

    @ViewBuilder private var portionPicker: some View {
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
        Text("About \((portion.grams * quantity).integerText()) g")
            .font(Typo.callout).foregroundStyle(Palette.ink2)
            .frame(maxWidth: .infinity)
    }

    private var gramsField: some View {
        VStack(alignment: .leading, spacing: Spacing.s) {
            SectionLabel(text: "Weight")
            NumberField(title: "Grams", value: $grams, range: gramsRange,
                        unit: "g", allowsDecimal: false, prompt: "0",
                        onValidationChange: { isGramsInputValid = $0 })
                .font(Typo.title2)
                .padding(Spacing.m)
                .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Palette.surface))
            Text("Type the weight from a kitchen scale or the package.")
                .font(Typo.caption).foregroundStyle(Palette.ink2)
        }
    }

    private var preview: some View {
        let biggest = nutrients.plateAmounts().map(\.1).max() ?? 0.5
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
        return VStack(alignment: .leading, spacing: Spacing.s) {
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
            HStack {
                Text("Energy").font(Typo.body).foregroundStyle(Palette.ink)
                Spacer()
                Text("\(nutrients.calories.integerText()) kcal").font(Typo.body.monospacedDigit()).foregroundStyle(Palette.ink2)
            }
            .accessibilityElement(children: .combine)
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
