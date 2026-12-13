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
    var onRepeated: (MealLog.Logged, Meal) -> Void
    var onOpenProfile: () -> Void

    @State private var now = Date.now
    @State private var pipCheer = 0
    @Environment(\.askPip) private var askPip
    @Environment(\.dynamicTypeSize) private var typeSize
    /// At accessibility text sizes the add controls are too tall to float over the plate, so they scroll with it (#98).
    private var controlsInline: Bool { typeSize.isAccessibilitySize }
    private let clock = Timer.publish(every: 30, on: .main, in: .common).autoconnect()

    private var today: Date { Calendar.current.startOfDay(for: now) }
    private var todays: [MealEntry] { entries.filter { $0.day == today } }
    private var todaysFoods: [LoggedFood] { todays.flatMap(\.foods) }
    private var currentEntry: MealEntry? { MealLog.entry(for: currentMeal, on: today, in: entries) }

    var body: some View {
        ZStack(alignment: .bottom) {
            HillsBackground(tint: currentMeal.color)

            // The controls sit below the scroll area, not over it, so the usual chips and the hint
            // under Add can never overlap (#126). The content fades out just above the controls.
            VStack(spacing: 0) {
                GeometryReader { geo in
                    ScrollView {
                        VStack(spacing: Spacing.l) {
                            header
                            if !profileStore.targets.isPersonal {
                                ProfileBanner(action: onOpenProfile, compact: true)
                                    .padding(.horizontal, Spacing.screen)
                            }
                            TodayPlate(foods: todaysFoods, day: today, status: slotStatus, current: currentMeal,
                                       pipMood: profileStore.profile.pipEnabled ? pipMood : nil,
                                       pipCheer: pipCheer,
                                       onSelect: select)
                                .frame(maxWidth: plateSide(geo.size.height))
                                .padding(.horizontal, Spacing.l)
                            if controlsInline { askPipButton }
                            limitNote
                            if !profileStore.profile.simpleToday { usualChips }
                            if controlsInline { bottomControls }
                            Spacer(minLength: Spacing.l)
                        }
                        .padding(.top, Spacing.m)
                    }
                    .scrollIndicators(.hidden)
                    .mask {
                        VStack(spacing: 0) {
                            Color.black
                            if !controlsInline {
                                LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom)
                                    .frame(height: Spacing.l)
                            }
                        }
                    }
                    .statusBarBackdrop()
                }

                if !controlsInline {
                    bottomControls
                        .padding(.top, Spacing.s)
                }
            }
        }
        .onReceive(clock) { now = $0 }
        .onChange(of: todaysFoods.count) { old, new in
            // Pip cheers whenever food lands on today's plate.
            if new > old { pipCheer += 1 }
        }
    }

    // MARK: State

    /// The whole plate, Pip included, fits above the Add bar on first look (#133).
    /// At accessibility sizes everything scrolls, so the plate keeps its full size.
    private func plateSide(_ height: CGFloat) -> CGFloat {
        controlsInline ? 360 : min(360, max(240, height * 0.58))
    }

    private var slotStatus: [Meal: TodayPlate.SlotStatus] {
        var result: [Meal: TodayPlate.SlotStatus] = [:]
        for entry in todays {
            if entry.skipped { result[entry.meal] = .skipped }
            else if !entry.foods.isEmpty || entry.photo != nil { result[entry.meal] = .logged }
        }
        return result
    }

    private var loggedEntries: [MealEntry] {
        todays.filter { $0.skipped || !$0.foods.isEmpty || $0.photo != nil }.sorted { $0.meal.order < $1.meal.order }
    }

    private var pipMood: PipView.Mood { PipMood.today(entries, now: now) }

    private var greeting: String {
        switch Calendar.current.component(.hour, from: now) {
        case 5..<12: return "Good morning"
        case 12..<17: return "Good afternoon"
        case 17..<22: return "Good evening"
        default: return "Hello, night owl"
        }
    }

    private func select(_ meal: Meal) {
        if meal == currentMeal, let entry = currentEntry, !entry.foods.isEmpty || entry.photo != nil || entry.skipped {
            onEdit(entry)
        } else {
            Haptics.tick()
            withAnimation(Motion.snappy) { currentMeal = meal }
        }
    }

    // MARK: Pieces

    /// A visible way into Ask Pip for anyone who doesn't long-press (#88).
    @ViewBuilder private var askPipButton: some View {
        if let askPip {
            Button { askPip.open() } label: {
                Label("Ask Pip about today", systemImage: "bubble.left.and.text.bubble.right")
                    .font(Typo.callout.weight(.semibold))
                    .padding(.horizontal, 14)
                    .frame(minHeight: 44)
                    .background(Capsule().fill(Palette.surface))
            }
            .buttonStyle(PressDownStyle())
            .foregroundStyle(Palette.ink)
        }
    }

    private var header: some View {
        HStack(alignment: .center, spacing: Spacing.s) {
            greetingText
            if !controlsInline { askPipHeaderButton }
            if profileStore.profile.showWater { WaterButton() }
        }
        .padding(.horizontal, Spacing.screen)
    }

    /// Ask Pip beside Water, drawn the same way: a 56-point mark with a caption (#133, #137).
    @ViewBuilder private var askPipHeaderButton: some View {
        if let askPip {
            Button { askPip.open() } label: {
                VStack(spacing: 4) {
                    Image(systemName: "bubble.left.and.text.bubble.right.fill")
                        .font(.system(size: 24, weight: .semibold))
                        .foregroundStyle(currentMeal.ink.opacity(0.85))
                        .frame(width: 56, height: 56)
                    Text("Ask Pip").font(Typo.caption).foregroundStyle(Palette.ink2)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(PressDownStyle())
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Ask Pip about today")
            .accessibilityAddTraits(.isButton)
        }
    }

    private var greetingText: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(now.formatted(.dateTime.weekday(.wide).month(.wide).day()))
                .font(Typo.callout)
                .foregroundStyle(Palette.ink2)
            Text(greeting)
                .font(Typo.largeTitle)
                .foregroundStyle(Palette.ink)
                .lineLimit(2)
                .minimumScaleFactor(0.7)
                .accessibilityAddTraits(.isHeader)
            if let window = EatingWindowClock.line(for: profileStore.profile, now: now) {
                Label(window, systemImage: "clock")
                    .font(Typo.caption.weight(.semibold))
                    .foregroundStyle(Palette.ink2)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder private var limitNote: some View {
        let total = todaysFoods.reduce(Nutrients.zero) { $0 + $1.nutrients }
        let targets = profileStore.targets
        let reached = [
            total.saturatedFat >= Double(targets.saturatedFat) ? "saturated fat" : nil,
            total.addedSugar >= Double(targets.addedSugar) ? "added sugar" : nil
        ].compactMap { $0 }
        if !reached.isEmpty {
            HStack(alignment: .top, spacing: Spacing.m) {
                SoftShape(kind: .sunny, seed: 4).fill(Palette.butter)
                    .frame(width: 24, height: 24)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Today’s \(reached.joined(separator: " and ")) limit is reached")
                        .font(Typo.headline).foregroundStyle(Palette.ink)
                    Text(Limits.message).font(Typo.caption).foregroundStyle(Palette.ink2)
                }
                Spacer(minLength: 0)
            }
            .padding(Spacing.m)
            // On the surface color, so it reads in dark mode and doesn't look like an alarm on Today (#138).
            .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Palette.surface))
            .padding(.horizontal, Spacing.screen)
            .accessibilityElement(children: .combine)
        }
    }

    /// Meals eaten in this slot more than once in the last four weeks, one tap to have again.
    private var usuals: [MealEntry] {
        guard currentEntry?.foods.isEmpty ?? true else { return [] }
        guard let cutoff = Calendar.current.date(byAdding: .day, value: -28, to: today) else { return [] }
        let candidates = entries.filter { $0.meal == currentMeal && $0.day < today && $0.day >= cutoff && !$0.foods.isEmpty }
        return Dictionary(grouping: candidates, by: \.signature)
            .filter { $0.value.count >= 2 }
            .sorted { $0.value.count > $1.value.count }
            .prefix(3)
            .compactMap { $0.value.max { $0.day < $1.day } }
    }

    @ViewBuilder private var usualChips: some View {
        let list = usuals
        if !list.isEmpty {
            VStack(alignment: .leading, spacing: Spacing.s) {
                Text("Usual for \(currentMeal.name.lowercased())")
                    .font(Typo.callout.weight(.semibold))
                    .foregroundStyle(Palette.ink2)
                    .padding(.horizontal, Spacing.screen)
                ScrollView(.horizontal) {
                    HStack(spacing: Spacing.s) {
                        ForEach(list) { usual in
                            Button {
                                if let logged = MealLog.repeatMeal(usual, as: currentMeal, day: today, method: "usual", context: context) {
                                    onRepeated(logged, currentMeal)
                                }
                            } label: {
                                HStack(spacing: 8) {
                                    HStack(spacing: -6) {
                                        ForEach(Array(Set(usual.foods.map { $0.nutrients.dominantGroup ?? .other })).prefix(3), id: \.self) { g in
                                            GroupShapeView(group: g, seed: 3, slab: false).frame(width: 20, height: 20)
                                        }
                                    }
                                    Text(usual.summary).font(Typo.headline).foregroundStyle(Palette.ink).lineLimit(1)
                                }
                                .padding(.horizontal, 16)
                                .frame(minHeight: 48)
                                .background(
                                    ZStack {
                                        Capsule().fill(Palette.rim).offset(y: 3)
                                        Capsule().fill(Palette.surface)
                                    }
                                )
                            }
                            .buttonStyle(PressDownStyle())
                            .accessibilityLabel("Have \(usual.summary) again for \(currentMeal.name.lowercased())")
                        }
                    }
                    .padding(.horizontal, Spacing.screen)
                    .padding(.bottom, 4)
                }
                .scrollIndicators(.hidden)
            }
        }
    }

    private var bottomControls: some View {
        // The plate ring picks the meal; the chip that repeated it is gone, and its extras sit in ⋯ (#133).
        VStack(alignment: .leading, spacing: Spacing.m) {
            AddMealButton(meal: currentMeal,
                          onAdd: { UsageLog.shared.tap("add-meal"); onAdd(currentMeal) },
                          onCamera: { UsageLog.shared.tap("add-photo"); onCamera(currentMeal) }) {
                mealMenuItems
            }
            if loggedEntries.isEmpty && !profileStore.profile.simpleToday {
                // Full ink: the hills behind it are too bright for the secondary gray in dark mode (#136).
                Text("Snap it, search it, or just describe it.")
                    .font(Typo.callout.weight(.semibold))
                    .foregroundStyle(Palette.ink)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
            }
        }
        .padding(.horizontal, Spacing.screen)
        // The tab bar already insets this screen, so only a little breathing room (issue #48).
        .padding(.bottom, Spacing.m)
    }

    @ViewBuilder private var mealMenuItems: some View {
        Picker("Meal", selection: $currentMeal) {
            ForEach(Meal.allCases) { meal in
                Text(meal.name).tag(meal)
            }
        }
        let recents = MealLog.recentMeals(in: entries, limit: 6)
        if !recents.isEmpty {
            Menu {
                ForEach(recents) { recent in
                    Button {
                        if let logged = MealLog.repeatMeal(recent, as: currentMeal, day: today, method: "recent", context: context) {
                            onRepeated(logged, currentMeal)
                        }
                    } label: {
                        Text("\(recent.summary) · \(recent.meal.shortName)")
                    }
                }
            } label: { Label("Log a recent meal", systemImage: "arrow.counterclockwise") }
        }
        Divider()
        if let entry = currentEntry, entry.skipped {
            Button {
                MealLog.unskip(entry, context: context)
            } label: { Label("Undo “didn’t eat”", systemImage: "arrow.uturn.backward") }
        } else if currentEntry?.canSkip ?? true {
            Button {
                Haptics.tick()
                MealLog.skip(currentMeal, day: today, context: context)
            } label: { Label("Didn’t eat \(currentMeal.name.lowercased())", systemImage: "moon.zzz") }
        }
    }
}

enum Limits {
    /// Portion Size's limit message (APP_CONFIG.MESSAGES.portion_summary_warning).
    static let message = "There’s a daily limit for saturated fat and added sugar—try to keep your intake under these amounts."
}
