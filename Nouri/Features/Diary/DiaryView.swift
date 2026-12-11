import SwiftUI
import SwiftData

/// A week of plates. Tap a day to see what was on it, or add to a day you missed.
struct DiaryView: View {
    @Query(sort: \MealEntry.loggedAt) private var entries: [MealEntry]
    var onAdd: (Meal, Date) -> Void
    var onEdit: (MealEntry) -> Void

    @State private var selectedDay = Calendar.current.startOfDay(for: .now)
    @State private var weekOffset = 0
    @State private var showMonth = false
    @State private var showJump = false
    @State private var jumpDate = Date.now
    @State private var mode: Mode = .week

    enum Mode: String, CaseIterable, Identifiable {
        case week = "Week", history = "History"
        var id: String { rawValue }
    }

    @Environment(ProfileStore.self) private var profileStore
    /// Weeks start on the day chosen in Me (#55).
    private var calendar: Calendar { profileStore.profile.weekCalendar }

    private var weekDays: [Date] {
        let today = calendar.startOfDay(for: .now)
        let shifted = calendar.date(byAdding: .day, value: weekOffset * 7, to: today) ?? today
        let start = calendar.dateInterval(of: .weekOfYear, for: shifted)?.start ?? shifted
        return (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: start) }
    }

    private func entries(on day: Date) -> [MealEntry] {
        entries.filter { $0.day == day }.sorted { $0.meal.order < $1.meal.order }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: Spacing.l) {
                    Picker("View", selection: $mode) {
                        ForEach(Mode.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .padding(.horizontal, Spacing.screen)

                    if mode == .week {
                        weekStrip
                        dayDetail
                    } else {
                        history
                    }
                    Spacer(minLength: 120)
                }
                .padding(.top, Spacing.s)
            }
            .background(dayTint.ignoresSafeArea())
            .navigationTitle("Diary")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Menu {
                        Button { jumpDate = selectedDay; showJump = true } label: { Label("Jump to date", systemImage: "calendar.badge.clock") }
                        Button { showMonth = true } label: { Label("Month of plates", systemImage: "square.grid.3x3") }
                        Button { go(to: .now) } label: { Label("Today", systemImage: "sun.max") }
                    } label: { Image(systemName: "calendar") }
                    .accessibilityLabel("Dates")
                }
            }
            .sheet(isPresented: $showMonth) {
                MonthView(entries: entries) { day in
                    go(to: day)
                    showMonth = false
                }
            }
            .sheet(isPresented: $showJump) {
                NavigationStack {
                    DatePicker("Date", selection: $jumpDate, in: ...Date.now, displayedComponents: .date)
                        .datePickerStyle(.graphical)
                        .tint(Palette.accent)
                        .padding()
                        .navigationTitle("Jump to date")
                        .navigationBarTitleDisplayMode(.inline)
                        .toolbar {
                            ToolbarItem(placement: .cancellationAction) { Button("Cancel") { showJump = false } }
                            ToolbarItem(placement: .confirmationAction) {
                                Button("Go") { go(to: jumpDate); showJump = false }.bold()
                            }
                        }
                }
                .presentationDetents([.medium, .large])
            }
        }
    }

    /// Selects a day and shows its week.
    private func go(to date: Date) {
        let day = calendar.startOfDay(for: date)
        let today = calendar.startOfDay(for: .now)
        let thisWeek = calendar.dateInterval(of: .weekOfYear, for: today)?.start ?? today
        let thatWeek = calendar.dateInterval(of: .weekOfYear, for: day)?.start ?? day
        let days = calendar.dateComponents([.day], from: thisWeek, to: thatWeek).day ?? 0
        withAnimation(Motion.snappy) {
            weekOffset = ((Double(days) / 7)).safeInt
            selectedDay = day
            mode = .week
        }
    }

    /// Every logged day, newest first.
    @ViewBuilder private var history: some View {
        let days = Array(Set(entries.map(\.day))).sorted(by: >)
        if days.isEmpty {
            VStack(spacing: Spacing.m) {
                PipView(mood: .calm, size: 72)
                Text("Logged days will gather here, newest first.")
                    .font(Typo.callout).foregroundStyle(Palette.ink2)
            }
            .padding(.top, Spacing.xl)
        } else {
            LazyVStack(spacing: Spacing.s) {
                ForEach(days, id: \.self) { day in
                    let dayEntries = entries(on: day)
                    Button { go(to: day) } label: {
                        HStack(spacing: Spacing.m) {
                            PlateView(foods: dayEntries.flatMap(\.foods), day: day, breathing: false)
                                .frame(width: 56, height: 56)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(day.isToday ? "Today" : day.formatted(.dateTime.weekday(.wide).month().day().year()))
                                    .font(Typo.headline).foregroundStyle(Palette.ink)
                                Text(dayEntries.map { $0.meal.shortName }.joined(separator: " · "))
                                    .font(Typo.caption).foregroundStyle(Palette.ink2).lineLimit(1)
                            }
                            Spacer(minLength: 0)
                            Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(Palette.ink2)
                        }
                        .padding(Spacing.s)
                        .padding(.trailing, Spacing.s)
                        .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Palette.surface))
                    }
                    .buttonStyle(PressDownStyle())
                }
            }
            .padding(.horizontal, Spacing.screen)
        }
    }

    /// A faint wash of the day's main food group.
    private var dayTint: some View {
        let foods = entries(on: selectedDay).flatMap(\.foods)
        let group = foods.reduce(Nutrients.zero) { $0 + $1.nutrients }.dominantGroup
        return ZStack {
            Palette.canvas
            if let group { group.swatch.light.opacity(0.22) }
        }
        .animation(Motion.gentle, value: group)
    }

    private var weekStrip: some View {
        VStack(spacing: Spacing.s) {
            HStack {
                Button { withAnimation(Motion.snappy) { weekOffset -= 1 } } label: { Image(systemName: "chevron.left") }
                    .accessibilityLabel("Previous week")
                Spacer()
                Text(weekTitle).font(Typo.headline).foregroundStyle(Palette.ink)
                Spacer()
                Button { withAnimation(Motion.snappy) { weekOffset += 1 } } label: { Image(systemName: "chevron.right") }
                    .disabled(weekOffset >= 0)
                    .accessibilityLabel("Next week")
            }
            .font(.body.weight(.bold))
            .foregroundStyle(Palette.ink)
            .padding(.horizontal, Spacing.screen)

            HStack(spacing: 6) {
                ForEach(weekDays, id: \.self) { day in
                    let selected = day == selectedDay
                    let future = day > calendar.startOfDay(for: .now)
                    Button {
                        Haptics.tick()
                        withAnimation(Motion.snappy) { selectedDay = day }
                    } label: {
                        VStack(spacing: 4) {
                            Text(day.formatted(.dateTime.weekday(.narrow)))
                                .font(Typo.caption)
                                .foregroundStyle(Palette.ink2)
                            PlateView(foods: entries(on: day).flatMap(\.foods), day: day, breathing: false)
                                .frame(width: 40, height: 40)
                                .opacity(future ? 0.35 : 1)
                            Text(day.formatted(.dateTime.day()))
                                .font(Typo.callout.weight(selected ? .bold : .regular))
                                .foregroundStyle(Palette.ink)
                        }
                        .padding(.vertical, 8)
                        .frame(maxWidth: .infinity)
                        .background(RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .fill(selected ? Palette.surface : Color.clear))
                    }
                    .buttonStyle(.plain)
                    .disabled(future)
                    .accessibilityLabel(day.formatted(.dateTime.weekday(.wide).month().day()))
                    .accessibilityValue("\(entries(on: day).count) meals")
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
            .padding(.horizontal, Spacing.m)
        }
        .gesture(DragGesture(minimumDistance: 30).onEnded { value in
            if value.translation.width > 60 { withAnimation(Motion.snappy) { weekOffset -= 1 } }
            if value.translation.width < -60, weekOffset < 0 { withAnimation(Motion.snappy) { weekOffset += 1 } }
        })
    }

    private var weekTitle: String {
        guard let first = weekDays.first, let last = weekDays.last else { return "" }
        if weekOffset == 0 { return "This week" }
        if weekOffset == -1 { return "Last week" }
        return "\(first.formatted(.dateTime.month(.abbreviated).day())) – \(last.formatted(.dateTime.month(.abbreviated).day()))"
    }

    private var dayDetail: some View {
        let dayEntries = entries(on: selectedDay)
        return VStack(spacing: Spacing.m) {
            HStack(alignment: .bottom) {
                Text(selectedDay.isToday ? "Today" : selectedDay.formatted(.dateTime.weekday(.wide).month(.wide).day()))
                    .font(Typo.title)
                    .foregroundStyle(Palette.ink)
                    .frame(maxWidth: .infinity, alignment: .leading)
                // Pip roams free here, no badge or circle (issue #46).
                PipCompanion(size: 48)
            }
            .padding(.horizontal, Spacing.screen)
            .padding(.top, Spacing.s)

            VStack(spacing: Spacing.s) {
                ForEach(Meal.allCases) { meal in
                    if let entry = dayEntries.first(where: { $0.meal == meal }) {
                        Button { onEdit(entry) } label: { MealRow(entry: entry) }
                            .buttonStyle(PressDownStyle())
                    } else {
                        Button { onAdd(meal, selectedDay) } label: {
                            HStack(spacing: Spacing.m) {
                                MealGlyph(meal: meal, size: 26)
                                Text(meal.name).font(Typo.body).foregroundStyle(Palette.ink2)
                                Spacer()
                                Image(systemName: "plus").foregroundStyle(Palette.ink2)
                            }
                            .padding(.horizontal, Spacing.m)
                            .frame(minHeight: 52)
                            .background(RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .strokeBorder(Palette.rim, style: StrokeStyle(lineWidth: 1.5, dash: [5, 4])))
                        }
                        .buttonStyle(PressDownStyle())
                        .accessibilityLabel("Add \(meal.name)")
                    }
                }
                if profileStore.profile.showWater { waterRow }
            }
            .padding(.horizontal, Spacing.screen)
        }
    }

    /// Water for the selected day: tap the drop if you had some, long press to say how much (issue #49).
    private var waterRow: some View {
        HStack(spacing: Spacing.m) {
            WaterButton(day: selectedDay)
                .id(CivilDay.key(for: selectedDay))
            VStack(alignment: .leading, spacing: 2) {
                Text("Water").font(Typo.headline).foregroundStyle(Palette.ink)
                Text("Tap the drop if you had some").font(Typo.caption).foregroundStyle(Palette.ink2)
            }
            .accessibilityHidden(true)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, Spacing.s)
        .padding(.vertical, 2)
        .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Color(hex: 0x7FC4EC).opacity(0.18)))
    }
}

struct MealRow: View {
    let entry: MealEntry

    var body: some View {
        HStack(spacing: Spacing.m) {
            if let data = entry.photo, let image = UIImage(data: data) {
                Image(uiImage: image).resizable().scaledToFill()
                    .frame(width: 48, height: 48)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            } else {
                ZStack {
                    RoundedRectangle(cornerRadius: 14, style: .continuous).fill(entry.meal.color.opacity(0.45))
                    MealGlyph(meal: entry.meal, size: 26, color: entry.meal.ink)
                }
                .frame(width: 48, height: 48)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.meal.name).font(Typo.caption).foregroundStyle(Palette.ink2)
                Text(entry.summary).font(Typo.headline).foregroundStyle(Palette.ink).lineLimit(2)
                    .multilineTextAlignment(.leading)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(Palette.ink2)
        }
        .padding(Spacing.s)
        .padding(.trailing, Spacing.s)
        .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Palette.surface))
        .accessibilityElement(children: .combine)
        .accessibilityHint("Edit this meal")
    }
}
