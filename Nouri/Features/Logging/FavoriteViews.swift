import SwiftUI
import SwiftData

/// Name a favorite and say how many servings it makes.
struct SaveFavoriteSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    let ingredients: [FavoriteStore.Ingredient]
    var suggestedName: String = ""
    var onSaved: () -> Void = {}

    @State private var name = ""
    @State private var servings = 1.0
    @State private var pinned = true

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Name, e.g. Sunday pancakes", text: $name)
                    Stepper(value: $servings, in: 1...24, step: 1) {
                        LabeledContent("Makes", value: servings == 1 ? "1 serving" : "\(Int(servings)) servings")
                    }
                    Toggle("Pin to the top", isOn: $pinned)
                } footer: {
                    Text("For a recipe, say how many servings these ingredients make. Next time, choose how many you had and Nouri scales it.")
                }
                Section("Ingredients") {
                    ForEach(Array(ingredients.enumerated()), id: \.offset) { _, item in
                        LabeledContent(item.name, value: amount(item))
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(Palette.canvas)
            .navigationTitle("Save as favorite")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        if FavoriteStore.save(name: name, servings: servings, pinned: pinned, ingredients: ingredients, context: context) != nil {
                            Haptics.success()
                            onSaved()
                            dismiss()
                        }
                    }
                    .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .saveProblemAlert(inSheet: true)
            .onAppear { if name.isEmpty { name = suggestedName } }
        }
    }

    private func amount(_ item: FavoriteStore.Ingredient) -> String {
        item.portion.label == Portion.gramsLabel ? "\(item.quantity.safeInt) g" : "\(Fractions.format(item.quantity)) × \(item.portion.label)"
    }
}

/// "How many servings did you have?" before a favorite goes into the basket, where each ingredient can still be changed.
struct UseFavoriteSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(FoodDatabase.self) private var database
    let favorite: FavoriteMeal
    var onAdd: ([DraftFood]) -> Void

    @State private var had = 1.0

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Stepper(value: $had, in: 0.5...24, step: 0.5) {
                        LabeledContent("You had", value: had == 1 ? "1 serving" : "\(Fractions.format(had)) servings")
                    }
                } footer: {
                    if favorite.servings != 1 {
                        Text("The recipe makes \(Fractions.format(favorite.servings)) servings.")
                    }
                }
                Section("Goes into the basket") {
                    ForEach(FavoriteStore.drafts(for: favorite, servingsHad: had, database: database)) { draft in
                        LabeledContent(draft.food.name, value: draft.amountDescription)
                    }
                }
                Section {
                } footer: {
                    Text("You can change or remove any ingredient in the basket before saving.")
                }
            }
            .scrollContentBackground(.hidden)
            .background(Palette.canvas)
            .navigationTitle(favorite.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add") {
                        onAdd(FavoriteStore.drafts(for: favorite, servingsHad: had, database: database))
                        dismiss()
                    }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

/// Me → Favorites and recipes: pin, rename, change servings, remove.
struct FavoritesView: View {
    @Environment(\.modelContext) private var context
    @Query private var favorites: [FavoriteMeal]

    var body: some View {
        List {
            if favorites.isEmpty {
                Text("Save a meal as a favorite from the basket when you add food, or from a meal in the Diary.")
                    .font(Typo.callout).foregroundStyle(Palette.ink2)
            }
            ForEach(FavoriteStore.ordered(favorites)) { favorite in
                NavigationLink { FavoriteEditView(favorite: favorite) } label: {
                    HStack {
                        if favorite.pinned { Image(systemName: "pin.fill").foregroundStyle(Palette.ink2).font(.caption) }
                        VStack(alignment: .leading, spacing: 2) {
                            Text(favorite.name).font(Typo.headline)
                            Text("\(favorite.foods.count) ingredients · makes \(Fractions.format(favorite.servings))")
                                .font(Typo.caption).foregroundStyle(Palette.ink2)
                        }
                    }
                }
                .swipeActions(edge: .leading) {
                    Button(favorite.pinned ? "Unpin" : "Pin") {
                        favorite.pinned.toggle()
                        _ = MealLog.save(context)
                    }
                    .tint(Palette.accent)
                }
                .swipeActions(edge: .trailing) {
                    Button("Remove", role: .destructive) {
                        context.delete(favorite)
                        _ = MealLog.save(context)
                    }
                }
            }
        }
        .scrollContentBackground(.hidden)
        .contentMargins(.bottom, 96, for: .scrollContent)
        .background(Palette.canvas)
        .navigationTitle("Favorites and recipes")
    }
}

struct FavoriteEditView: View {
    @Environment(\.modelContext) private var context
    @Bindable var favorite: FavoriteMeal

    var body: some View {
        Form {
            Section {
                TextField("Name", text: $favorite.name)
                Stepper(value: $favorite.servings, in: 1...24, step: 1) {
                    LabeledContent("Makes", value: favorite.servings == 1 ? "1 serving" : "\(Fractions.format(favorite.servings)) servings")
                }
                Toggle("Pinned", isOn: $favorite.pinned)
            }
            Section {
                ForEach(favorite.sortedFoods) { item in
                    LabeledContent(item.name, value: item.portionLabel == Portion.gramsLabel
                                   ? "\(item.quantity.safeInt) g" : "\(Fractions.format(item.quantity)) × \(item.portionLabel)")
                }
                .onDelete { offsets in
                    // A favorite keeps at least one ingredient; remove the whole favorite from the list instead.
                    let items = favorite.sortedFoods
                    guard items.count - offsets.count >= 1 else { return }
                    for i in offsets { context.delete(items[i]) }
                }
            } header: {
                Text("Ingredients")
            } footer: {
                Text("Swipe to remove an ingredient. To change amounts, adjust them in the basket when you use it.")
            }
        }
        .scrollContentBackground(.hidden)
        .background(Palette.canvas)
        .navigationTitle(favorite.name)
        .onDisappear { _ = MealLog.save(context) }
    }
}
