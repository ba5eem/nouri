import SwiftUI
import SwiftData

/// Search results for a query; a comma-separated description shows a few results per phrase.
struct FoodSearchResults: View {
    @Environment(FoodDatabase.self) private var database
    let query: String
    var onPick: (Food) -> Void

    var body: some View {
        let phrases = SearchIndex.phrases(in: query)
        let groups = phrases.count > 1 ? phrases : [query]
        VStack(alignment: .leading, spacing: Spacing.l) {
            if let error = database.loadError {
                Text(error)
                    .font(Typo.callout)
                    .foregroundStyle(Palette.ink2)
                Button("Try again") {
                    Task { await database.load() }
                }
                .buttonStyle(PressDownStyle())
            } else if database.isLoaded {
                ForEach(groups, id: \.self) { phrase in
                    let found = database.search(phrase, limit: groups.count > 1 ? 4 : 20)
                    VStack(alignment: .leading, spacing: Spacing.s) {
                        if groups.count > 1 { SectionLabel(text: phrase) }
                        if found.isEmpty {
                            Text("Nothing found for “\(phrase)”. Try a simpler word.")
                                .font(Typo.callout).foregroundStyle(Palette.ink2)
                        }
                        ForEach(found) { food in
                            FoodRow(food: food) {
                                UsageLog.shared.search(phrase)
                                onPick(food)
                            }
                        }
                    }
                }
            } else {
                ProgressView("Opening the pantry…").frame(maxWidth: .infinity)
            }
        }
    }
}

struct FoodRow: View {
    let food: Food
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: Spacing.m) {
                GroupShapeView(group: food.group, seed: UInt64(food.id), slab: false)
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
                        let recents = MealLog.recentFoods(in: entries).compactMap { database.food(id: $0.foodID) }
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
