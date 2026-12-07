import SwiftUI

/// The day's plate: one soft shape per food group per food, in the order they were eaten.
/// The plate is a still life, never a progress ring.
struct PlateView: View {
    let placements: [PlateShapePlacement]
    var breathing: Bool = true
    var showsRim: Bool = true
    var emptyHint: String? = nil
    /// Share of the plate radius the food may use.
    var contentScale: Double = 0.92

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            let radius = side / 2
            ZStack {
                if showsRim {
                    Circle().fill(Palette.rim)
                        .offset(y: radius * 0.035)
                    Circle().fill(Palette.plate)
                    Circle().strokeBorder(Palette.rim, lineWidth: max(2, radius * 0.06))
                        .padding(radius * 0.08)
                }
                if placements.isEmpty, let emptyHint {
                    Text(emptyHint)
                        .font(Typo.callout)
                        .foregroundStyle(Palette.ink2)
                        .multilineTextAlignment(.center)
                        .padding(radius * 0.35)
                }
                TimelineView(.animation(minimumInterval: 1 / 30, paused: !breathing || reduceMotion)) { context in
                    let t = context.date.timeIntervalSinceReferenceDate
                    ZStack {
                        ForEach(placements) { p in
                            let phase = (breathing && !reduceMotion) ? t * 2 * .pi / 20 + Double(p.seed % 7) : 0
                            GroupShapeView(group: p.group, seed: p.seed, phase: phase)
                                .frame(width: p.radius * 2 * radius * contentScale, height: p.radius * 2 * radius * contentScale)
                                .rotationEffect(.degrees(p.rotation))
                                .position(x: radius + p.x * radius * contentScale, y: radius + p.y * radius * contentScale)
                                .transition(reduceMotion ? .opacity : .asymmetric(
                                    insertion: .scale(scale: 0.2).combined(with: .offset(y: -radius * 0.5)).combined(with: .opacity),
                                    removal: .scale(scale: 0.6).combined(with: .opacity)))
                        }
                    }
                }
            }
            .frame(width: side, height: side)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .aspectRatio(1, contentMode: .fit)
        .animation(reduceMotion ? Motion.effect : Motion.bouncy, value: placements.map(\.id))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
    }

    private var accessibilityText: String {
        guard !placements.isEmpty else { return "Empty plate" }
        let groups = Dictionary(grouping: placements, by: \.group)
        let parts = FoodGroup.allCases.compactMap { g -> String? in
            guard let n = groups[g]?.count else { return nil }
            return "\(n) \(g.name.lowercased())"
        }
        return "Plate with " + parts.joined(separator: ", ")
    }
}

extension PlateView {
    init(foods: [LoggedFood], day: Date, breathing: Bool = true, showsRim: Bool = true, emptyHint: String? = nil,
         contentScale: Double = 0.92) {
        let items = PlateLayout.items(for: foods.sorted { $0.addedAt < $1.addedAt })
        self.init(placements: PlateLayout.layout(items, seed: PlateLayout.seed(for: day)),
                  breathing: breathing, showsRim: showsRim, emptyHint: emptyHint, contentScale: contentScale)
    }
}
