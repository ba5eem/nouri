import SwiftUI
import SwiftData

/// For the curious: how the plate balanced out. Gentle comparisons to MyPlate guidance, no scores.
struct InsightsView: View {
    @Environment(ProfileStore.self) private var profileStore
    @Query(sort: \MealEntry.loggedAt) private var entries: [MealEntry]

    enum Span: String, CaseIterable, Identifiable {
        case today = "Today", week = "7 days", month = "30 days"
        var id: String { rawValue }
        var days: Int { self == .today ? 1 : (self == .week ? 7 : 30) }
    }

    @State private var span: Span = .week

    private var range: [MealEntry] {
        let today = Calendar.current.startOfDay(for: .now)
        guard let start = Calendar.current.date(byAdding: .day, value: -(span.days - 1), to: today) else { return [] }
        return entries.filter { $0.day >= start && $0.day <= today }
    }

    /// Days that have at least one meal; averages use these so missed days don't drag things down.
    private var loggedDays: Int { max(1, Set(range.map(\.day)).count) }

    private var average: Nutrients {
        range.reduce(Nutrients.zero) { $0 + $1.nutrients }.scaled(1 / Double(loggedDays))
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: Spacing.l) {
                    Picker("Period", selection: $span) {
                        ForEach(Span.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)

                    if range.isEmpty {
                        VStack(spacing: Spacing.m) {
                            PipView(mood: .calm, size: 80)
                            Text("Nothing here yet. Once a few meals are on the plate, you'll see how they balance.")
                                .font(Typo.body).foregroundStyle(Palette.ink2).multilineTextAlignment(.center)
                        }
                        .padding(.vertical, Spacing.xl)
                    } else {
                        balanceCard
                        groupsCard
                        energyCard
                        limitsCard
                        topFoodsCard
                    }

                    Text("Daily amounts follow the Dietary Guidelines for Americans 2020–2025 (MyPlate). Food data from USDA FNDDS. Estimates only, not medical advice.")
                        .font(Typo.caption)
                        .foregroundStyle(Palette.ink2)
                        .multilineTextAlignment(.center)
                        .padding(.top, Spacing.s)

                    Spacer(minLength: 110)
                }
                .padding(Spacing.screen)
            }
            .background(Palette.canvas)
            .navigationTitle("Insights")
        }
    }

    private var targets: PlateTargets { profileStore.targets }

    // A plate split the MyPlate way, each quarter filled by how close the average came.
    private var balanceCard: some View {
        Card {
            VStack(alignment: .leading, spacing: Spacing.m) {
                Text(span == .today ? "Today's plate" : "An average day").font(Typo.title2).foregroundStyle(Palette.ink)
                HStack(alignment: .center, spacing: Spacing.l) {
                    BalancePlate(shares: FoodGroup.plateGroups.map { g in
                        let target = targets.amount(for: g)
                        return (g, target > 0 ? min(1, average.amount(for: g) / target) : 0)
                    })
                    .frame(width: 170, height: 170)
                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(FoodGroup.plateGroups) { g in
                            HStack(spacing: 6) {
                                SoftShape(kind: g.shape, seed: 2).fill(g.swatch.fill).frame(width: 14, height: 14)
                                Text(g.name).font(Typo.callout).foregroundStyle(Palette.ink)
                            }
                        }
                    }
                }
                .frame(maxWidth: .infinity)
            }
        }
    }

    private var groupsCard: some View {
        Card {
            VStack(alignment: .leading, spacing: Spacing.m) {
                Text("Food groups").font(Typo.title2).foregroundStyle(Palette.ink)
                ForEach(FoodGroup.plateGroups) { g in
                    GroupBar(group: g, amount: average.amount(for: g), target: targets.amount(for: g))
                }
                if !targets.isPersonal {
                    Text("These are general amounts. Add a few details in Me for amounts that fit you.")
                        .font(Typo.caption).foregroundStyle(Palette.ink2)
                }
            }
        }
    }

    private var energyCard: some View {
        let need = Double(targets.calories)
        let eaten = average.calories
        return Card {
            VStack(alignment: .leading, spacing: Spacing.s) {
                Text("Energy").font(Typo.title2).foregroundStyle(Palette.ink)
                Text("\(Int(eaten.rounded())) kcal\(span == .today ? "" : " a day")")
                    .font(Typo.number).foregroundStyle(Palette.ink)
                GeometryReader { geo in
                    let width = geo.size.width
                    let scale = width / max(need * 1.4, eaten * 1.05, 1)
                    ZStack(alignment: .leading) {
                        Capsule().fill(Palette.rim)
                        Capsule().fill(Palette.butter.opacity(0.7))
                            .frame(width: need * 0.2 * scale)
                            .offset(x: need * 0.9 * scale)
                        Capsule().fill(Color(hex: 0xFFB33F))
                            .frame(width: max(10, min(width, eaten * scale)), height: 10)
                    }
                }
                .frame(height: 14)
                .accessibilityHidden(true)
                Text("Estimated need around \(targets.calories) kcal\(targets.isPersonal ? "" : " (general)").")
                    .font(Typo.callout).foregroundStyle(Palette.ink2)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var limitsCard: some View {
        Card {
            VStack(alignment: .leading, spacing: Spacing.s) {
                Text("Worth keeping an eye on").font(Typo.title2).foregroundStyle(Palette.ink)
                limitRow("Saturated fat", value: average.saturatedFat, limit: Double(targets.saturatedFat))
                limitRow("Added sugars", value: average.addedSugar, limit: Double(targets.addedSugar))
                Text("Guidelines suggest less than 10% of energy from each.")
                    .font(Typo.caption).foregroundStyle(Palette.ink2)
            }
        }
    }

    private func limitRow(_ name: String, value: Double, limit: Double) -> some View {
        HStack {
            Text(name).font(Typo.body).foregroundStyle(Palette.ink)
            Spacer()
            Text("\(Int(value.rounded())) g of about \(Int(limit)) g")
                .font(Typo.callout.monospacedDigit()).foregroundStyle(Palette.ink2)
        }
        .accessibilityElement(children: .combine)
    }

    private var topFoodsCard: some View {
        let counts = Dictionary(grouping: range.flatMap(\.foods), by: \.name).mapValues(\.count)
        let top = counts.sorted { $0.value == $1.value ? $0.key < $1.key : $0.value > $1.value }.prefix(5)
        return Card {
            VStack(alignment: .leading, spacing: Spacing.s) {
                Text("Favorites").font(Typo.title2).foregroundStyle(Palette.ink)
                ForEach(Array(top), id: \.key) { name, count in
                    HStack {
                        Text(name.shortFoodName).font(Typo.body).foregroundStyle(Palette.ink).lineLimit(1)
                        Spacer()
                        Text("\(count)×").font(Typo.callout.monospacedDigit()).foregroundStyle(Palette.ink2)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }
}

/// MyPlate proportions — vegetables 30%, grains 30%, protein 20%, fruit 20% — with dairy as a cup alongside.
/// Each wedge fills from the center by how close the average came to the daily amount.
struct BalancePlate: View {
    let shares: [(FoodGroup, Double)]

    private func share(_ g: FoodGroup) -> Double { shares.first { $0.0 == g }?.1 ?? 0 }

    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            let plateR = side * 0.4
            let center = CGPoint(x: plateR + 4, y: side / 2)
            let wedges: [(FoodGroup, Double, Double)] = [
                (.vegetables, -90, 18), (.grains, 18, 126), (.protein, 126, 198), (.fruit, 198, 270)
            ]
            ZStack {
                Circle().fill(Palette.plate).frame(width: plateR * 2.2, height: plateR * 2.2).position(center)
                ForEach(wedges, id: \.0) { group, start, end in
                    WedgeShape(start: .degrees(start), end: .degrees(end), fraction: 1)
                        .fill(group.swatch.light.opacity(0.45))
                        .frame(width: plateR * 2, height: plateR * 2).position(center)
                    WedgeShape(start: .degrees(start), end: .degrees(end), fraction: max(0.08, share(group)))
                        .fill(group.swatch.fill)
                        .frame(width: plateR * 2, height: plateR * 2).position(center)
                }
                let cupR = side * 0.13
                ZStack {
                    Circle().fill(FoodGroup.dairy.swatch.light)
                    Circle().fill(FoodGroup.dairy.swatch.fill)
                        .scaleEffect(max(0.15, share(.dairy)))
                }
                .frame(width: cupR * 2, height: cupR * 2)
                .position(x: side - cupR, y: side * 0.18)
            }
        }
        .animation(Motion.gentle, value: shares.map(\.1))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Plate balance")
        .accessibilityValue(shares.map { "\($0.0.name) \(Int(($0.1 * 100).rounded())) percent of daily amount" }.joined(separator: ", "))
    }
}

/// A pie wedge with a gently wavy outer edge, filled from the center.
struct WedgeShape: Shape {
    var start: Angle
    var end: Angle
    var fraction: Double

    var animatableData: Double {
        get { fraction }
        set { fraction = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let c = CGPoint(x: rect.midX, y: rect.midY)
        let r = min(rect.width, rect.height) / 2 * sqrt(max(0, min(1, fraction)))
        var p = Path()
        p.move(to: c)
        let steps = 40
        for i in 0...steps {
            let a = start.radians + (end.radians - start.radians) * Double(i) / Double(steps)
            let wave = 1 + 0.025 * sin(a * 9)
            p.addLine(to: CGPoint(x: c.x + CGFloat(cos(a) * wave) * r, y: c.y + CGFloat(sin(a) * wave) * r))
        }
        p.closeSubpath()
        return p
    }
}

struct GroupBar: View {
    let group: FoodGroup
    let amount: Double
    let target: Double

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                SoftShape(kind: group.shape, seed: 4).fill(group.swatch.fill).frame(width: 18, height: 18)
                Text(group.name).font(Typo.body).foregroundStyle(Palette.ink)
                Spacer()
                Text("\(format(amount)) of \(format(target)) \(group.unit)")
                    .font(Typo.callout.monospacedDigit()).foregroundStyle(Palette.ink2)
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(group.swatch.light.opacity(0.5))
                    Capsule().fill(group.swatch.fill)
                        .frame(width: max(8, geo.size.width * min(1, target > 0 ? amount / target : 0)))
                }
            }
            .frame(height: 10)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(group.name)
        .accessibilityValue("\(format(amount)) of \(format(target)) \(group.unit)")
    }

    private func format(_ v: Double) -> String { v.formatted(.number.precision(.fractionLength(0...1))) }
}
