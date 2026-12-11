import SwiftUI

/// A month of tiny plates.
struct MonthView: View {
    let entries: [MealEntry]
    var onPick: (Date) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var monthOffset = 0

    @Environment(ProfileStore.self) private var profileStore
    private var calendar: Calendar { profileStore.profile.weekCalendar }

    private var month: Date {
        calendar.date(byAdding: .month, value: monthOffset, to: calendar.startOfDay(for: .now)) ?? .now
    }

    private var cells: [Date?] {
        guard let interval = calendar.dateInterval(of: .month, for: month) else { return [] }
        let first = interval.start
        let leading = (calendar.component(.weekday, from: first) - calendar.firstWeekday + 7) % 7
        let count = calendar.range(of: .day, in: .month, for: first)?.count ?? 30
        return Array(repeating: nil, count: leading) + (0..<count).compactMap { calendar.date(byAdding: .day, value: $0, to: first) }
    }

    /// Weekday initials in the order the grid uses, from the chosen first day.
    private var weekdayLetters: [String] {
        let symbols = calendar.veryShortStandaloneWeekdaySymbols
        let first = calendar.firstWeekday - 1
        return (0..<7).map { symbols[(first + $0) % 7] }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: Spacing.m) {
                    HStack {
                        Button { monthOffset -= 1 } label: { Image(systemName: "chevron.left") }
                            .accessibilityLabel("Previous month")
                        Spacer()
                        Text(month.formatted(.dateTime.month(.wide).year())).font(Typo.title2)
                        Spacer()
                        Button { monthOffset += 1 } label: { Image(systemName: "chevron.right") }
                            .disabled(monthOffset >= 0)
                            .accessibilityLabel("Next month")
                    }
                    .foregroundStyle(Palette.ink)
                    HStack(spacing: 6) {
                        ForEach(Array(weekdayLetters.enumerated()), id: \.offset) { _, letter in
                            Text(letter).font(Typo.caption).foregroundStyle(Palette.ink2).frame(maxWidth: .infinity)
                        }
                    }
                    .accessibilityHidden(true)
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 7), spacing: 10) {
                        ForEach(Array(cells.enumerated()), id: \.offset) { _, day in
                            if let day {
                                let foods = entries.filter { $0.day == day }.flatMap(\.foods)
                                let future = day > calendar.startOfDay(for: .now)
                                Button { onPick(day) } label: {
                                    VStack(spacing: 2) {
                                        PlateView(foods: foods, day: day, breathing: false)
                                            .opacity(future ? 0.3 : 1)
                                        Text(day.formatted(.dateTime.day())).font(Typo.caption).foregroundStyle(Palette.ink2)
                                    }
                                }
                                .buttonStyle(.plain)
                                .disabled(future)
                                .accessibilityLabel(day.formatted(.dateTime.month().day()))
                                .accessibilityValue(foods.isEmpty ? "Nothing logged" : "\(foods.count) foods")
                            } else {
                                Color.clear.frame(height: 1)
                            }
                        }
                    }
                }
                .padding(Spacing.screen)
            }
            .background(Palette.canvas)
            .navigationTitle("Month")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } } }
        }
    }
}
