import SwiftUI
import SwiftData
import Combine

struct TodayView: View {
    @Environment(\.modelContext) private var context
    @Environment(ProfileStore.self) private var profileStore
    @Query(sort: \MealEntry.loggedAt) private var entries: [MealEntry]

    @Binding var currentMeal: Meal
    var onAdd: (Meal) -> Void
    var onCamera: (Meal) -> Void
    var onEdit: (MealEntry) -> Void
    var onRepeated: ([LoggedFood], Meal) -> Void

    @State private var now = Date.now
    private let clock = Timer.publish(every: 60, on: .main, in: .common).autoconnect()

    private var today: Date { Calendar.current.startOfDay(for: now) }
    private var todays: [MealEntry] { entries.filter { $0.day == today } }
    private var todaysFoods: [LoggedFood] { todays.flatMap(\.foods) }

    var body: some View {
        ZStack(alignment: .bottom) {
            HillsBackground(tint: currentMeal.color)

            ScrollView {
                VStack(spacing: Spacing.l) {
                    header
                    PlateView(foods: todaysFoods, day: today,
                              emptyHint: todaysFoods.isEmpty ? "Your plate fills as you eat." : nil)
                        .frame(maxWidth: 330)
                        .padding(.horizontal, Spacing.l)
                    mealRow
                    usualCard
                    Spacer(minLength: 150)
                }
                .padding(.top, Spacing.s)
            }
            .scrollIndicators(.hidden)

            AddMealButton(meal: currentMeal, onAdd: { onAdd(currentMeal) }, onCamera: { onCamera(currentMeal) })
                .padding(.horizontal, Spacing.screen)
                .padding(.bottom, 96)
        }
        .onReceive(clock) { now = $0 }
    }

    private var greeting: String {
        let hour = Calendar.current.component(.hour, from: now)
        switch hour {
        case 5..<12: return "Good morning"
        case 12..<17: return "Good afternoon"
        case 17..<22: return "Good evening"
        default: return "Hello, night owl"
        }
    }

    private var pipMood: PipView.Mood {
        let hour = Calendar.current.component(.hour, from: now)
        if todaysFoods.isEmpty { return (hour < 6 || hour >= 23) ? .asleep : .calm }
        let groups = Set(todaysFoods.flatMap { $0.nutrients.plateAmounts().map(\.0) })
        return groups.count >= 4 ? .delighted : .content
    }

    private var header: some View {
        HStack(alignment: .center, spacing: Spacing.m) {
            VStack(alignment: .leading, spacing: 2) {
                Text(now.formatted(.dateTime.weekday(.wide).month().day()))
                    .font(Typo.callout)
                    .foregroundStyle(Palette.ink2)
                Text(greeting)
                    .font(Typo.largeTitle)
                    .foregroundStyle(Palette.ink)
                    .lineLimit(2)
                    .minimumScaleFactor(0.7)
            }
            Spacer()
            if profileStore.profile.pipEnabled {
                PipView(mood: pipMood, size: 56)
            }
        }
        .padding(.horizontal, Spacing.screen)
    }

    private var mealRow: some View {
        ScrollView(.horizontal) {
            HStack(spacing: Spacing.s) {
                ForEach(Meal.allCases) { meal in
                    let entry = MealLog.entry(for: meal, on: today, in: entries)
                    MealChip(meal: meal, count: entry?.foods.count ?? 0, selected: meal == currentMeal) {
                        if let entry, meal == currentMeal {
                            onEdit(entry)
                        } else {
                            Haptics.tick()
                            withAnimation(Motion.snappy) { currentMeal = meal }
                        }
                    }
                }
            }
            .padding(.horizontal, Spacing.screen)
        }
        .scrollIndicators(.hidden)
    }

    @ViewBuilder private var usualCard: some View {
        if MealLog.entry(for: currentMeal, on: today, in: entries) == nil,
           let usual = MealLog.usual(for: currentMeal, before: today, in: entries) {
            Card {
                HStack(spacing: Spacing.m) {
                    PlateView(foods: usual.foods, day: usual.day, breathing: false)
                        .frame(width: 56, height: 56)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Your usual \(currentMeal.name.lowercased())")
                            .font(Typo.caption)
                            .foregroundStyle(Palette.ink2)
                        Text(usual.summary)
                            .font(Typo.headline)
                            .foregroundStyle(Palette.ink)
                            .lineLimit(2)
                    }
                    Spacer(minLength: 0)
                    Button("Again") {
                        let inserted = MealLog.repeatMeal(usual, as: currentMeal, day: today, context: context)
                        onRepeated(inserted, currentMeal)
                    }
                    .buttonStyle(SlabButtonStyle(fill: currentMeal.color, slab: currentMeal.ink.opacity(0.35),
                                                 foreground: currentMeal.ink, depth: 3))
                    .accessibilityLabel("Have your usual \(currentMeal.name.lowercased()) again")
                }
            }
            .padding(.horizontal, Spacing.screen)
            .transition(.opacity.combined(with: .move(edge: .bottom)))
        }
    }
}

struct MealChip: View {
    let meal: Meal
    let count: Int
    let selected: Bool
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                MealGlyph(meal: meal, size: 18, color: selected ? meal.ink : meal.color)
                Text(meal.shortName)
                if count > 0 {
                    Image(systemName: "checkmark")
                        .font(.caption.weight(.bold))
                }
            }
        }
        .buttonStyle(ChipStyle(selected: selected, tint: meal.color, ink: meal.ink))
        .accessibilityLabel(meal.name)
        .accessibilityValue(count > 0 ? "\(count) foods logged" : "Nothing logged")
        .accessibilityHint(selected && count > 0 ? "Opens this meal" : "Selects this meal")
    }
}
