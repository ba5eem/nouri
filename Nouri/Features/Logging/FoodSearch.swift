import SwiftUI
import SwiftData

/// Search results for a query; a comma-separated description shows a few results per phrase.
/// Ranking runs off the main thread after a short pause in typing, and only the newest query's results are shown (#34).
struct FoodSearchResults: View {
    @Environment(FoodDatabase.self) private var database
    @Environment(\.modelContext) private var context
    @Query(sort: \PersonalFood.name) private var personal: [PersonalFood]
    let query: String
    var onPick: (Food) -> Void
    @State private var addingFood = false

    @State private var results: [PhraseResults] = []
    @State private var shownQuery = ""

    /// What to do when the food list won't open. Never suggests deleting the app, which would erase the diary (#64).
    static let catalogHelp = "Search needs Nouri’s built-in food list. Try again. If it keeps failing, update Nouri in the App Store, or restart your iPhone. Your meals are safe. Please don’t delete Nouri: that erases your diary. If you need to reinstall, first export a backup (Me → Your data), or use Settings → General → iPhone Storage → Nouri → Offload App, which keeps your data."

    /// Results can be picked only when they belong to the query on screen.
    static func isCurrent(shown: String, query: String) -> Bool { shown == query }

    /// Long pastes are capped so one search can't stall the phone.
    static let maxPhrases = 8
    static let maxLength = 300

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.l) {
            if let error = database.loadError {
                VStack(alignment: .leading, spacing: Spacing.s) {
                    Label(error, systemImage: "exclamationmark.triangle")
                        .font(Typo.headline).foregroundStyle(Palette.ink)
                    Text(Self.catalogHelp)
                        .font(Typo.callout).foregroundStyle(Palette.ink2)
                    Button("Try again") { Task { await retryLoad() } }
                        .buttonStyle(ChipStyle(selected: true, tint: Palette.butter, ink: Palette.ink))
                }
                .padding(Spacing.m)
                .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Palette.surface))
            } else if !database.isLoaded {
                ProgressView("Opening the pantry…").frame(maxWidth: .infinity)
            }
            myFoods
            ForEach(results) { group in
                VStack(alignment: .leading, spacing: Spacing.s) {
                    if results.count > 1 { SectionLabel(text: group.phrase) }
                    if group.foods.isEmpty && database.isLoaded && shownQuery == query {
                        Text("Nothing found for “\(group.phrase)”. Try a simpler word.")
                            .font(Typo.callout).foregroundStyle(Palette.ink2)
                    }
                    // Rows from an earlier query stay visible but can't be picked until the new results arrive (#63).
                    let current = Self.isCurrent(shown: shownQuery, query: query)
                    ForEach(group.foods) { food in
                        FoodRow(food: food) {
                            guard Self.isCurrent(shown: shownQuery, query: query) else { return }
                            UsageLog.shared.search(group.phrase, picked: true)
                            onPick(food)
                        }
                        .disabled(!current)
                        .opacity(current ? 1 : 0.45)
                    }
                }
            }
            if database.isLoaded && !query.trimmingCharacters(in: .whitespaces).isEmpty {
                Button { addingFood = true } label: {
                    Label("Can’t find it? Add “\(query.trimmingCharacters(in: .whitespaces))” as my food", systemImage: "plus.square.dashed")
                        .font(Typo.callout.weight(.semibold))
                        .multilineTextAlignment(.leading)
                }
                .foregroundStyle(Palette.ink)
                .padding(.top, Spacing.xs)
            }
        }
        .sheet(isPresented: $addingFood) {
            PersonalFoodEditor(initialName: query) { food in onPick(food) }
        }
        .task(id: TaskKey(query: query, loaded: database.isLoaded)) {
            await refresh()
        }
    }

    /// Personal foods matching the query, above the USDA results (#72).
    @ViewBuilder private var myFoods: some View {
        let phrases = SearchIndex.phrases(in: query)
        let matches = personal.filter { food in (phrases.isEmpty ? [query] : phrases).contains { food.matches($0) } }
        if !matches.isEmpty {
            VStack(alignment: .leading, spacing: Spacing.s) {
                SectionLabel(text: "My foods")
                ForEach(matches.prefix(6)) { item in
                    FoodRow(food: item.food) { onPick(item.food) }
                }
            }
        }
    }

    /// After a successful retry, run the one-time repair that waits for the food list (from PR #43).
    private func retryLoad() async {
        await database.load()
        if database.isLoaded {
            SaturatedFatFix.runOnce(database: database, context: context)
        }
    }

    private struct TaskKey: Equatable { let query: String; let loaded: Bool }

    struct PhraseResults: Identifiable, Sendable {
        let id: Int
        let phrase: String
        let foods: [Food]
    }

    private func refresh() async {
        guard database.isLoaded else { results = []; return }
        let text = String(query.prefix(Self.maxLength))
        // Debounce: a new keystroke cancels this task before the work starts.
        if !shownQuery.isEmpty || !results.isEmpty {
            try? await Task.sleep(for: .milliseconds(120))
            if Task.isCancelled { return }
        }
        let index = database.searchIndex
        let maxPhrases = Self.maxPhrases
        let ranked = await Task.detached(priority: .userInitiated) { () -> [PhraseResults] in
            let phrases = Array(SearchIndex.phrases(in: text).prefix(maxPhrases))
            let groups = phrases.count > 1 ? phrases : [text]
            let limit = groups.count > 1 ? 4 : 20
            return groups.enumerated().map { PhraseResults(id: $0.offset, phrase: $0.element, foods: index.search($0.element, limit: limit)) }
        }.value
        guard !Task.isCancelled else { return }  // newest query wins
        results = ranked
        shownQuery = query
    }
}

struct FoodRow: View {
    let food: Food
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: Spacing.m) {
                GroupShapeView(group: food.group, seed: food.id.shapeSeed, slab: false)
                    .frame(width: 30, height: 30)
                VStack(alignment: .leading, spacing: 1) {
                    Text(food.name).font(Typo.body).foregroundStyle(Palette.ink).multilineTextAlignment(.leading)
                    Text(subtitle).font(Typo.caption).foregroundStyle(Palette.ink2)
                }
                Spacer(minLength: 0)
                Image(systemName: "plus").font(.body.weight(.bold)).foregroundStyle(Palette.ink2)
            }
            .padding(.vertical, 10)
            .padding(.horizontal, Spacing.m)
            .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Palette.surface))
        }
        .buttonStyle(PressDownStyle())
        .accessibilityLabel(food.name)
        .accessibilityIdentifier("foodResult")
        .accessibilityValue(subtitle)
        .accessibilityHint("Choose an amount")
    }

    private var subtitle: String {
        let kind: String
        switch food.kind {
        case .beverage: kind = "Drink"
        case .meatless: kind = "Meatless"
        case .meatProtein, .other: kind = food.group == .other ? (food.category.isEmpty ? "Food" : food.category) : food.group.name
        }
        return "\(kind) · \(food.defaultPortion.label)"
    }
}

/// Search field in Nouri's style.
struct SearchField: View {
    let prompt: String
    @Binding var text: String
    var focused: FocusState<Bool>.Binding

    var body: some View {
        HStack(spacing: Spacing.s) {
            Image(systemName: "magnifyingglass").foregroundStyle(Palette.ink2)
            TextField(prompt, text: $text)
                .font(Typo.body)
                .focused(focused)
                .submitLabel(.search)
                .autocorrectionDisabled()
                .accessibilityIdentifier("foodSearch")
                .onSubmit { UsageLog.shared.search(text) }
            if !text.isEmpty {
                Button { text = "" } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(Palette.ink2)
                }
                .accessibilityLabel("Clear search")
            }
        }
        .padding(.horizontal, Spacing.m)
        .frame(minHeight: 50)
        .background(Capsule().fill(Palette.surface))
        .overlay(Capsule().strokeBorder(Palette.rim, lineWidth: 1.5))
    }
}

/// Pick one food (used for each photo tag): search, then choose the amount.
struct FoodPickerSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(FoodDatabase.self) private var database
    @Query(sort: \MealEntry.loggedAt, order: .reverse) private var entries: [MealEntry]
    let meal: Meal
    let title: String
    var onPicked: (Food, Portion, Double) -> Void

    @State private var query = ""
    @State private var chosen: Food?
    @FocusState private var focused: Bool

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.l) {
                    SearchField(prompt: "What is it? e.g. banana", text: $query, focused: $focused)
                    if query.trimmingCharacters(in: .whitespaces).isEmpty {
                        let recents = MealLog.recentFoods(in: entries).map { database.food(id: $0.foodID) ?? Food.snapshot(of: $0) }
                        if !recents.isEmpty {
                            SectionLabel(text: "Recently enjoyed")
                            ForEach(recents) { food in
                                FoodRow(food: food) { chosen = food }
                            }
                        }
                    } else {
                        FoodSearchResults(query: query) { chosen = $0 }
                    }
                }
                .padding(Spacing.screen)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(Palette.canvas)
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            }
            .keyboardDoneButton()
            .navigationDestination(item: $chosen) { food in
                PortionView(food: food, portion: food.defaultPortion, quantity: 1, meal: meal, confirmTitle: "Tag it") { portion, quantity in
                    onPicked(food, portion, quantity)
                    dismiss()
                }
            }
            .onAppear { focused = true }
        }
    }
}
