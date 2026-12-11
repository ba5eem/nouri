import SwiftUI
import SwiftData
import Charts

/// For the curious: how the plate balanced out against MyPlate guidance. Always shown, zeros included.
struct InsightsView: View {
    @Environment(ProfileStore.self) private var profileStore
    @Query(sort: \MealEntry.loggedAt) private var entries: [MealEntry]
    var onOpenProfile: () -> Void = {}

    enum Span: String, CaseIterable, Identifiable {
        case day = "Day", week = "7 days", month = "30 days"
        var id: String { rawValue }
        var days: Int { self == .day ? 1 : (self == .week ? 7 : 30) }
    }

    @State private var span: Span = .day
    @State private var day = Calendar.current.startOfDay(for: .now)
    @State private var detailGroup: FoodGroup?

    private var calendar: Calendar { .current }
    private var today: Date { calendar.startOfDay(for: .now) }
    private var targets: PlateTargets { profileStore.targets }

    private var rangeEntries: [MealEntry] {
        if span == .day { return entries.filter { $0.day == day } }
        guard let start = calendar.date(byAdding: .day, value: -(span.days - 1), to: today) else { return [] }
        return entries.filter { $0.day >= start && $0.day <= today }
    }

    /// Days with at least one food; averages use these so missed days don't drag things down.
    private var loggedDays: Int {
        span == .day ? 1 : max(1, Set(rangeEntries.filter { !$0.foods.isEmpty }.map(\.day)).count)
    }

    private var total: Nutrients { rangeEntries.reduce(Nutrients.zero) { $0 + $1.nutrients } }
    private var average: Nutrients { total.scaled(1 / Double(loggedDays)) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.l) {
                    HStack(alignment: .center, spacing: Spacing.m) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("For when you feel like nerding out")
                                .font(Typo.callout).foregroundStyle(Palette.ink2)
                            Text("The science behind your plate")
                                .font(Typo.largeTitle).foregroundStyle(Palette.ink)
                                .accessibilityAddTraits(.isHeader)
                        }
                        Spacer(minLength: 0)
                        PipCompanion(size: 52)
                    }

                    if !targets.isPersonal { ProfileBanner(action: onOpenProfile) }

                    WeeklyNotesCard()

                    Picker("Period", selection: $span) {
                        ForEach(Span.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)

                    if span == .day { dayStepper }

                    balanceCard
                    energyCard
                    limitsCard
                    trendCard
                    topFoodsCard

                    Text("Daily amounts follow the Dietary Guidelines for Americans 2025–2030, scaled to your energy estimate from the Dietary Reference Intakes (2023), or the eating pattern you chose in Me. Food data from USDA FNDDS. Estimates, not medical advice.")
                        .font(Typo.caption)
                        .foregroundStyle(Palette.ink2)

                    Spacer(minLength: 110)
                }
                .padding(Spacing.screen)
            }
            .background(Palette.canvas)
            .statusBarBackdrop()
            .toolbar(.hidden, for: .navigationBar)
            .sheet(item: $detailGroup) { group in
                GroupDetailView(group: group, entries: rangeEntries, target: targets.amount(for: group), days: loggedDays,
                                periodTitle: periodTitle)
                    .presentationDetents([.medium, .large])
            }
        }
    }

    private var periodTitle: String {
        switch span {
        case .day: return day == today ? "Today" : day.formatted(.dateTime.weekday(.wide).month().day())
        case .week: return "Average recorded day, last 7 days"
        case .month: return "Average recorded day, last 30 days"
        }
    }

    private var dayStepper: some View {
        HStack {
            Button { shiftDay(-1) } label: { Image(systemName: "chevron.left").frame(width: 44, height: 44) }
                .accessibilityLabel("Previous day")
            Spacer()
            Text(periodTitle).font(Typo.headline).foregroundStyle(Palette.ink)
            Spacer()
            Button { shiftDay(1) } label: { Image(systemName: "chevron.right").frame(width: 44, height: 44) }
                .disabled(day >= today)
                .accessibilityLabel("Next day")
        }
        .foregroundStyle(Palette.ink)
        .background(Capsule().fill(Palette.surface))
    }

    private func shiftDay(_ delta: Int) {
        if let d = calendar.date(byAdding: .day, value: delta, to: day), d <= today {
            Haptics.tick()
            withAnimation(Motion.snappy) { day = d }
        }
    }

    // A plate split the MyPlate way, each wedge filled by how close the day came, with dairy alongside.
    private var balanceCard: some View {
        Card {
            VStack(alignment: .leading, spacing: Spacing.m) {
                Text(span == .day ? "The plate" : "An average day").font(Typo.title2).foregroundStyle(Palette.ink)
                BalancePlate(shares: FoodGroup.plateGroups.map { g in
                    let target = targets.amount(for: g)
                    return (g, target > 0 ? min(1, average.amount(for: g) / target) : 0)
                })
                .frame(height: 230)
                .frame(maxWidth: .infinity)
                VStack(spacing: 2) {
                    ForEach(FoodGroup.plateGroups) { g in
                        Button { detailGroup = g } label: {
                            GroupBar(group: g, amount: average.amount(for: g), target: targets.amount(for: g))
                                .padding(.vertical, 6)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(PressDownStyle())
                        .accessibilityHint("Shows which foods contributed")
                    }
                }
                Text(evidenceNote + " Tap a food group to see which foods filled it.")
                    .font(Typo.caption).foregroundStyle(Palette.ink2)
            }
        }
    }

    /// Says what the numbers are built from, so a day without amounts never reads as a zero (#85).
    private var evidenceNote: String {
        let foodDays = Set(rangeEntries.filter { !$0.foods.isEmpty }.map(\.dayKey)).count
        if span == .day {
            if foodDays > 0 { return "Amounts you recorded." }
            let other = rangeEntries.contains { $0.photo != nil || !$0.note.isEmpty || $0.skipped }
            return other ? "No foods with amounts recorded this day, only photos, notes or skipped meals."
                         : "Nothing recorded this day."
        }
        if foodDays == 0 { return "No foods with amounts recorded in this period." }
        return "Averages use the \(foodDays) \(foodDays == 1 ? "day" : "days") with foods recorded; other days are left out, not counted as zero."
    }

    private var energyCard: some View {
        let need = Double(targets.calories)
        let eaten = average.calories
        return Card {
            VStack(alignment: .leading, spacing: Spacing.s) {
                HStack(alignment: .firstTextBaseline) {
                    Text(span == .day ? "Energy" : "Energy, average day").font(Typo.title2).foregroundStyle(Palette.ink)
                    Spacer()
                    Text("\(eaten.safeInt) of about \(targets.calories) kcal")
                        .font(Typo.callout.weight(.semibold).monospacedDigit()).foregroundStyle(Palette.ink)
                }
                GeometryReader { geo in
                    let width = geo.size.width
                    let scale = width / max(need * 1.25, eaten * 1.05, 1)
                    ZStack(alignment: .leading) {
                        Capsule().fill(Palette.rim)
                        Capsule().fill(FoodGroup.vegetables.swatch.light)
                            .frame(width: need * 0.2 * scale)
                            .offset(x: need * 0.9 * scale)
                        Circle().fill(Palette.ink)
                            .frame(width: 22, height: 22)
                            .offset(x: max(0, min(width - 22, eaten * scale - 11)))
                    }
                }
                .frame(height: 22)
                .accessibilityHidden(true)
                HStack {
                    Text("Recorded").font(Typo.caption).foregroundStyle(Palette.ink2)
                    Spacer()
                    Text("Your estimated need (DRI)\(targets.isPersonal ? "" : ", general")")
                        .font(Typo.caption).foregroundStyle(Palette.ink2)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var limitsCard: some View {
        let fatReached = average.saturatedFat >= Double(targets.saturatedFat)
        let sugarReached = average.addedSugar >= Double(targets.addedSugar)
        return Card {
            VStack(alignment: .leading, spacing: Spacing.m) {
                Text("Daily limits").font(Typo.title2).foregroundStyle(Palette.ink)
                LimitBar(name: "Saturated fat", value: average.saturatedFat, limit: Double(targets.saturatedFat))
                LimitBar(name: "Added sugars", value: average.addedSugar, limit: Double(targets.addedSugar))
                if fatReached || sugarReached {
                    HStack(alignment: .top, spacing: Spacing.s) {
                        Image(systemName: "exclamationmark.circle.fill").foregroundStyle(Color(hex: 0xC66A00))
                        Text(Limits.message).font(Typo.callout).foregroundStyle(Palette.ink)
                    }
                    .padding(Spacing.s)
                    .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color(hex: 0xFFF1E0)))
                    .accessibilityElement(children: .combine)
                } else {
                    Text("Guidelines suggest keeping each under 10% of daily energy.")
                        .font(Typo.caption).foregroundStyle(Palette.ink2)
                }
            }
        }
    }

    private struct DayPoint: Identifiable {
        let day: Date
        let evidence: DayEvidence
        /// Days split by gaps, so the line never bridges a day without amounts.
        let run: Int
        var id: Date { day }
        var calories: Double? { evidence.hasAmounts ? evidence.total.calories : nil }
    }

    /// One point per day with recorded amounts; days without them are gaps, not zeros (#85).
    private var trendPoints: [DayPoint] {
        let end = span == .day ? day : today
        let count = span == .month ? 30 : 14
        let days = (0..<count).reversed().compactMap { calendar.date(byAdding: .day, value: -$0, to: end) }
        let evidence = DayEvidence.days(days.map { CivilDay.key(for: $0, calendar: calendar) }, entries: entries)
        var run = 0
        var points: [DayPoint] = []
        for (d, e) in zip(days, evidence) {
            if !e.hasAmounts { run += 1 }
            points.append(DayPoint(day: d, evidence: e, run: run))
        }
        return points
    }

    private func trendDescription(_ points: [DayPoint]) -> String {
        let withAmounts = points.filter { $0.calories != nil }
        let noAmounts = points.filter { $0.evidence.kind == .noAmounts }.count
        let skipped = points.filter { $0.evidence.kind == .skippedOnly }.count
        let nothing = points.filter { $0.evidence.kind == .nothing }.count
        var parts = ["\(withAmounts.count) of \(points.count) days have amounts recorded"]
        if noAmounts > 0 { parts.append("\(noAmounts) only photos or notes") }
        if skipped > 0 { parts.append("\(skipped) only skipped meals") }
        if nothing > 0 { parts.append("\(nothing) nothing recorded") }
        if let high = withAmounts.compactMap(\.calories).max() { parts.append("highest \(high.safeInt) kcal") }
        return parts.joined(separator: ", ") + "."
    }

    private var trendCard: some View {
        let points = trendPoints
        return Card {
            VStack(alignment: .leading, spacing: Spacing.s) {
                Text("Trend").font(Typo.title2).foregroundStyle(Palette.ink)
                Text("Recorded energy per day, last \(points.count) days. Gaps are days without amounts.")
                    .font(Typo.caption).foregroundStyle(Palette.ink2)
                Chart {
                    RuleMark(y: .value("Estimated need", targets.calories))
                        .foregroundStyle(FoodGroup.vegetables.swatch.slab.opacity(0.6))
                        .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [4, 4]))
                    ForEach(points.filter { $0.calories != nil }) { p in
                        LineMark(x: .value("Day", p.day, unit: .day), y: .value("kcal", p.calories ?? 0),
                                 series: .value("Stretch", p.run))
                            .interpolationMethod(.catmullRom)
                            .foregroundStyle(FoodGroup.grains.swatch.slab)
                            .lineStyle(StrokeStyle(lineWidth: 3, lineCap: .round))
                        PointMark(x: .value("Day", p.day, unit: .day), y: .value("kcal", p.calories ?? 0))
                            .foregroundStyle(FoodGroup.grains.swatch.slab)
                            .symbolSize(18)
                    }
                }
                .chartYAxis { AxisMarks(position: .leading) }
                .frame(height: 170)
                .chartXScale(domain: (points.first?.day ?? today)...(points.last?.day ?? today))
                .accessibilityLabel("Recorded energy per day")
                .accessibilityValue(trendDescription(points))
            }
        }
    }

    private var topFoodsCard: some View {
        let counts = Dictionary(grouping: rangeEntries.flatMap(\.foods), by: \.name).mapValues(\.count)
        let top = counts.sorted { $0.value == $1.value ? $0.key < $1.key : $0.value > $1.value }.prefix(5)
        return Card {
            VStack(alignment: .leading, spacing: Spacing.s) {
                Text("Most logged").font(Typo.title2).foregroundStyle(Palette.ink)
                    .accessibilityAddTraits(.isHeader)
                if top.isEmpty {
                    Text("Foods you log most often in this period will show up here.").font(Typo.callout).foregroundStyle(Palette.ink2)
                } else {
                    Text("How many times each was logged. Saved favorites live in Me → Favorites and recipes.")
                        .font(Typo.caption).foregroundStyle(Palette.ink2)
                }
                ForEach(Array(top), id: \.key) { name, count in
                    HStack {
                        Text(name.shortFoodName).font(Typo.body).foregroundStyle(Palette.ink).lineLimit(1)
                        Spacer()
                        Text("\(count)×").font(Typo.callout.monospacedDigit()).foregroundStyle(Palette.ink2)
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(name.shortFoodName), logged \(count) \(count == 1 ? "time" : "times")")
                }
            }
        }
    }
}

struct LimitBar: View {
    let name: String
    let value: Double
    let limit: Double

    var body: some View {
        let share = limit > 0 ? value / limit : 0
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(name).font(Typo.body).foregroundStyle(Palette.ink)
                Spacer()
                Text("\(value.safeInt) of \(Int(limit)) g max")
                    .font(Typo.callout.monospacedDigit()).foregroundStyle(share >= 1 ? Color(hex: 0xC66A00) : Palette.ink2)
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Palette.rim)
                    Capsule().fill(share >= 1 ? Color(hex: 0xFF9839) : Color(hex: 0xFFCB7C))
                        .frame(width: max(8, geo.size.width * min(1, share)))
                }
            }
            .frame(height: 10)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(name)
        .accessibilityValue("\(value.safeInt) of \(Int(limit)) grams\(share >= 1 ? ", limit reached" : "")")
    }
}

/// Which foods filled a food group, and what share of the goal each one covered.
struct GroupDetailView: View {
    let group: FoodGroup
    let entries: [MealEntry]
    let target: Double
    let days: Int
    let periodTitle: String

    private struct Contribution: Identifiable {
        let name: String
        let amount: Double
        var id: String { name }
    }

    private var contributions: [Contribution] {
        var sums: [String: Double] = [:]
        for food in entries.flatMap(\.foods) {
            let amount = food.nutrients.amount(for: group) / Double(max(1, days))
            if amount > 0.001 { sums[food.name, default: 0] += amount }
        }
        return sums.map { Contribution(name: $0.key, amount: $0.value) }.sorted { $0.amount > $1.amount }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack(spacing: Spacing.m) {
                        GroupShapeView(group: group, seed: 4).frame(width: 44, height: 44)
                        VStack(alignment: .leading) {
                            Text(periodTitle).font(Typo.caption).foregroundStyle(Palette.ink2)
                            let sum = contributions.reduce(0) { $0 + $1.amount }
                            Text("\(format(sum)) of \(format(target)) \(group.unit)").font(Typo.headline)
                        }
                    }
                }
                Section("Foods") {
                    if contributions.isEmpty {
                        Text("No \(group.name.lowercased()) yet.").foregroundStyle(Palette.ink2)
                    }
                    ForEach(contributions) { c in
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text(c.name).font(Typo.body).lineLimit(2)
                                Spacer()
                                Text("\(((target > 0 ? c.amount / target * 100 : 0)).safeInt)% of goal")
                                    .font(Typo.callout.monospacedDigit()).foregroundStyle(group.swatch.ink)
                            }
                            Text("\(format(c.amount)) \(group.unit)").font(Typo.caption).foregroundStyle(Palette.ink2)
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(Palette.canvas)
            .navigationTitle(group.name)
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private func format(_ v: Double) -> String { v.formatted(.number.precision(.fractionLength(0...2))) }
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
        .accessibilityValue(shares.map { "\($0.0.name) \((($0.1 * 100)).safeInt) percent of daily amount" }.joined(separator: ", "))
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
                // Keto and paleo leave some groups out (#112).
                Text(target > 0 ? "\(format(amount)) of \(format(target)) \(group.unit)" : "\(format(amount)) \(group.unit) · not in your plan")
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
        .accessibilityValue(target > 0 ? "\(format(amount)) of \(format(target)) \(group.unit)" : "\(format(amount)) \(group.unit), not in your plan")
    }

    private func format(_ v: Double) -> String { v.formatted(.number.precision(.fractionLength(0...1))) }
}
