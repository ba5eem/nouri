import SwiftUI
import SwiftData

/// Add or change a food from a package label (#72). Only the name and "what it's mostly" are needed;
/// label numbers are optional.
struct PersonalFoodEditor: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Query private var all: [PersonalFood]
    var existing: PersonalFood? = nil
    var initialName: String = ""
    var onSaved: (Food) -> Void = { _ in }

    @State private var name = ""
    @State private var group: FoodGroup = .grains
    @State private var amount = 1.0
    @State private var servingLabel = "1 serving"
    @State private var servingGrams: Double? = nil
    @State private var calories: Double? = nil
    @State private var saturatedFat: Double? = nil
    @State private var addedSugar: Double? = nil
    @State private var loaded = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Name, e.g. Chocolate oat bar", text: $name)
                }
                Section {
                    groupChooser
                    if group != .other {
                        Picker("In one serving", selection: $amount) {
                            ForEach(PersonalFood.amountChoices(for: group), id: \.value) { Text($0.label).tag($0.value) }
                        }
                    }
                } header: {
                    Text("What’s it mostly?")
                } footer: {
                    Text(group == .other ? "Sweets, drinks, oils and snacks sit at the side of the plate."
                                         : "A guess is fine. It sets the shape on your plate.")
                }
                Section {
                    TextField("Serving, e.g. 1 bar", text: $servingLabel)
                    NumberField(title: "Serving weight", value: $servingGrams, unit: "g", prompt: "Optional", range: 1...5000)
                } header: {
                    Text("Serving")
                }
                Section {
                    NumberField(title: "Calories", value: $calories, unit: "kcal", prompt: "Optional", range: 0...5000)
                    NumberField(title: "Saturated fat", value: $saturatedFat, unit: "g", prompt: "Optional", range: 0...500)
                    NumberField(title: "Added sugars", value: $addedSugar, unit: "g", prompt: "Optional", range: 0...500)
                } header: {
                    Text("From the label (optional)")
                } footer: {
                    Text("Per serving. Saved only on this phone.")
                }
            }
            .scrollContentBackground(.hidden)
            .background(Palette.canvas)
            .navigationTitle(existing == nil ? "New food" : "Edit food")
            .navigationBarTitleDisplayMode(.inline)
            .keyboardDoneButton()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                        .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .saveProblemAlert(inSheet: true)
            .onAppear(perform: load)
        }
    }

    private var groupChooser: some View {
        HStack(spacing: 6) {
            ForEach(FoodGroup.allCases) { g in
                Button {
                    Haptics.tick()
                    group = g
                    amount = PersonalFood.defaultAmount(for: g)
                } label: {
                    VStack(spacing: 4) {
                        GroupShapeView(group: g, seed: 3, slab: false).frame(width: 28, height: 28)
                        Text(g.name).font(.system(size: 11, weight: .semibold, design: .rounded))
                            .foregroundStyle(Palette.ink).lineLimit(1).minimumScaleFactor(0.7)
                    }
                    .frame(maxWidth: .infinity, minHeight: 58)
                    .background(RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(g == group ? Palette.ink : Palette.rim, lineWidth: g == group ? 2 : 1))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(g.name)
                .accessibilityAddTraits(g == group ? .isSelected : [])
            }
        }
        .padding(.vertical, 4)
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        if let f = existing {
            name = f.name
            group = f.group
            servingLabel = f.servingLabel
            servingGrams = f.servingGrams
            calories = f.calories > 0 ? f.calories : nil
            saturatedFat = f.saturatedFat > 0 ? f.saturatedFat : nil
            addedSugar = f.addedSugar > 0 ? f.addedSugar : nil
            let choices = PersonalFood.amountChoices(for: f.group).map(\.value)
            amount = choices.contains(f.groupAmount) ? f.groupAmount : PersonalFood.defaultAmount(for: f.group)
        } else {
            name = initialName.trimmingCharacters(in: .whitespacesAndNewlines).capitalized(with: .current)
            amount = PersonalFood.defaultAmount(for: group)
        }
    }

    private func save() {
        let food = existing ?? {
            let f = PersonalFood(foodID: PersonalFood.newFoodID(existing: all), name: "")
            context.insert(f)
            return f
        }()
        food.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        food.group = group
        food.groupAmount = group == .other ? 0 : amount
        food.servingLabel = servingLabel.trimmingCharacters(in: .whitespaces).isEmpty ? "1 serving" : servingLabel
        // Without a weight, a serving counts as 100 g; amounts are per serving either way.
        food.servingGrams = servingGrams ?? 100
        food.calories = calories ?? 0
        food.saturatedFat = saturatedFat ?? 0
        food.addedSugar = addedSugar ?? 0
        guard MealLog.save(context) else { return }
        Haptics.success()
        let made = food.food
        dismiss()
        onSaved(made)
    }
}

/// Me → My foods: everything added from a label.
struct PersonalFoodsView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \PersonalFood.name) private var foods: [PersonalFood]
    @State private var editing: PersonalFood?
    @State private var adding = false

    var body: some View {
        List {
            if foods.isEmpty {
                Text("Can’t find something in search? Add it from the package label and it’ll show up under My foods.")
                    .font(Typo.callout).foregroundStyle(Palette.ink2)
            }
            ForEach(foods) { food in
                Button { editing = food } label: {
                    HStack(spacing: Spacing.m) {
                        GroupShapeView(group: food.group, seed: 3, slab: false).frame(width: 26, height: 26)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(food.name).font(Typo.headline).foregroundStyle(Palette.ink)
                            Text("\(food.group.name) · \(food.servingLabel)").font(Typo.caption).foregroundStyle(Palette.ink2)
                        }
                    }
                }
            }
            .onDelete { offsets in
                for i in offsets { context.delete(foods[i]) }
                _ = MealLog.save(context)
            }
        }
        .scrollContentBackground(.hidden)
        .contentMargins(.bottom, 96, for: .scrollContent)
        .background(Palette.canvas)
        .navigationTitle("My foods")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button { adding = true } label: { Image(systemName: "plus") }
                    .accessibilityLabel("Add a food")
            }
        }
        .sheet(item: $editing) { food in PersonalFoodEditor(existing: food) }
        .sheet(isPresented: $adding) { PersonalFoodEditor() }
    }
}

extension PersonalFood {
    /// Matches a search phrase by name, ignoring case and accents.
    func matches(_ phrase: String) -> Bool {
        let words = phrase.lowercased().folding(options: .diacriticInsensitive, locale: nil)
            .split(whereSeparator: { !$0.isLetter && !$0.isNumber })
        guard !words.isEmpty else { return false }
        let haystack = name.lowercased().folding(options: .diacriticInsensitive, locale: nil)
        return words.allSatisfy { haystack.contains($0) }
    }
}
