import SwiftUI

/// Today's plate: the six meal glyphs ring the plate, Pip sits on the rim,
/// and food shapes fill the middle as the day goes on.
struct TodayPlate: View {
    enum SlotStatus { case open, logged, skipped }

    let foods: [LoggedFood]
    let day: Date
    let status: [Meal: SlotStatus]
    let current: Meal
    var pipMood: PipView.Mood?
    var pipCheer: Int = 0
    var onSelect: (Meal) -> Void

    private var hasFood: Bool { !foods.isEmpty }

    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            let r = side / 2
            ZStack {
                Circle().fill(Palette.rim).offset(y: r * 0.04)
                Circle().fill(Palette.plate)
                Circle().stroke(Palette.rim, lineWidth: max(1.5, r * 0.012))
                    .frame(width: r * 1.68, height: r * 1.68)

                if hasFood {
                    PlateView(foods: foods, day: day, showsRim: false, contentScale: 0.74)
                        .frame(width: side, height: side)
                        .transition(.opacity)
                } else {
                    VStack(spacing: 4) {
                        Text("Today’s plate")
                            .font(Typo.display(26, relativeTo: .title))
                            .foregroundStyle(Palette.ink)
                        Text("fills up as you eat")
                            .font(Typo.callout)
                            .foregroundStyle(Palette.ink2)
                    }
                    .multilineTextAlignment(.center)
                    .frame(width: r * 1.0)
                    .transition(.opacity)
                }

                ForEach(Array(Meal.allCases.enumerated()), id: \.element) { index, meal in
                    let angle = Angle.degrees(-90 + Double(index) * 60)
                    let distance = hasFood ? r * 0.92 : r * 0.6
                    glyph(meal, r: r)
                        .position(x: r + cos(angle.radians) * distance, y: r + sin(angle.radians) * distance)
                }

                if let pipMood {
                    PipView(mood: pipMood, size: r * 0.4, cheer: pipCheer, askable: true)
                        .position(x: r + r * 0.84, y: r + r * 0.8)
                }
            }
            .frame(width: side, height: side)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .animation(Motion.bouncy, value: hasFood)
            .animation(Motion.snappy, value: current)
        }
        .aspectRatio(1, contentMode: .fit)
    }

    @ViewBuilder
    private func glyph(_ meal: Meal, r: CGFloat) -> some View {
        let s = status[meal] ?? .open
        let selected = meal == current
        let size = hasFood ? r * 0.12 : r * 0.2
        Button {
            onSelect(meal)
        } label: {
            ZStack {
                if selected {
                    Circle()
                        .strokeBorder(meal.color, style: StrokeStyle(lineWidth: max(1.5, r * 0.012), dash: [r * 0.025, r * 0.03]))
                        .frame(width: size * 2.1, height: size * 2.1)
                }
                MealGlyph(meal: meal, size: size)
                    .opacity(s == .skipped ? 0.35 : (selected || s == .logged ? 1 : 0.55))
                if s == .skipped {
                    Capsule().fill(Palette.ink2.opacity(0.7))
                        .frame(width: size * 1.1, height: max(1.5, size * 0.09))
                        .rotationEffect(.degrees(-35))
                }
                if s == .logged && !selected {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: max(10, size * 0.38), weight: .bold))
                        .foregroundStyle(meal.ink, Palette.plate)
                        .offset(x: size * 0.45, y: size * 0.4)
                }
            }
            .frame(width: max(44, size * 2.1), height: max(44, size * 2.1))
            .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(meal.name)
        .accessibilityValue(s == .logged ? "Logged" : (s == .skipped ? "Didn't eat" : "Not logged yet"))
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityHint(s == .logged && selected ? "Opens this meal" : "Selects this meal")
    }
}
