import SwiftUI
import SwiftData
import PhotosUI

/// Change a logged meal: description, amounts, foods, photo and tags, leftovers, slot; see its nutrition; delete it.
struct EditMealSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Environment(FoodDatabase.self) private var database
    @Bindable var entry: MealEntry
    var onAddMore: (Meal, Date) -> Void

    @State private var confirmDelete = false
    @State private var photoItem: PhotosPickerItem?
    @State private var leftoverItem: PhotosPickerItem?
    @State private var cameraTarget: CameraTarget?
    @State private var editingFood: LoggedFood?
    @State private var tagging = false
    @State private var tagDrafts: [DraftFood] = []
    @State private var pendingMove: Meal?
    @State private var savingFavorite = false

    enum CameraTarget: String, Identifiable { case meal, leftovers; var id: String { rawValue } }

    var body: some View {
        NavigationStack {
            List {
                headerSection
                if entry.skipped {
                    skippedSection
                } else {
                    descriptionSection
                    foodsSection
                    photoSection
                    if !entry.foods.isEmpty { leftoversSection }
                    nutritionSection
                }
                Section {
                    Button("Remove this meal", role: .destructive) { confirmDelete = true }
                }
            }
            .scrollContentBackground(.hidden)
            .background(Palette.canvas)
            .navigationTitle(entry.meal.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { finish() }.bold()
                }
            }
            .keyboardDoneButton()
            .saveProblemAlert(inSheet: true)
            .sheet(isPresented: $savingFavorite) {
                SaveFavoriteSheet(ingredients: FavoriteStore.ingredients(from: entry.sortedFoods),
                                  suggestedName: entry.note.components(separatedBy: "\n").first ?? "")
            }
            .confirmationDialog(moveTitle, isPresented: Binding(get: { pendingMove != nil }, set: { if !$0 { pendingMove = nil } }),
                                titleVisibility: .visible) {
                if let meal = pendingMove, let target = occupant(of: meal) {
                    Button("Swap the two meals") { swap(with: target) }
                    Button("Combine into \(meal.name.lowercased())") { combine(into: target) }
                    Button("Cancel", role: .cancel) { pendingMove = nil }
                }
            } message: {
                Text(moveMessage)
            }
            .confirmationDialog("Remove this meal?", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("Remove", role: .destructive) {
                    if MealLog.delete(entry, context: context) { dismiss() }
                }
            } message: {
                Text("Its foods and photos are removed too. This can’t be undone.")
            }
            .sheet(item: $editingFood) { food in
                NavigationStack {
                    PortionView(food: catalogFood(for: food), portion: currentPortion(of: food), quantity: food.quantity,
                                meal: entry.meal, confirmTitle: "Update") { portion, quantity in
                        food.portionLabel = portion.label
                        food.gramsPerUnit = portion.grams
                        food.quantity = quantity
                        MealLog.save(context)
                        editingFood = nil
                    }
                    .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { editingFood = nil } } }
                }
            }
            .fullScreenCover(item: $cameraTarget) { target in
                CameraPicker { image in
                    let data = image.mealPhotoData()
                    if target == .meal { replaceMealPhoto(with: data) } else { entry.leftoverPhoto = data }
                    MealLog.save(context)
                }
                .ignoresSafeArea()
            }
            .fullScreenCover(isPresented: $tagging, onDismiss: saveTags) {
                if let data = entry.photo, let image = UIImage(data: data) {
                    PhotoTagView(image: image, meal: entry.meal, drafts: $tagDrafts,
                                 onPhotoOnly: { note, count in
                                     // The form opens with the meal's note, so what's saved is what the person kept (#139).
                                     entry.note = note.trimmingCharacters(in: .whitespacesAndNewlines)
                                     entry.itemCount = count
                                     MealLog.save(context)
                                 },
                                 photoOnlyNote: entry.note,
                                 onRetake: { cameraTarget = .meal })
                }
            }
            .onChange(of: photoItem) { _, item in
                loadPhoto(item) { replaceMealPhoto(with: $0) }
                photoItem = nil
            }
            .onChange(of: leftoverItem) { _, item in
                loadPhoto(item) { entry.leftoverPhoto = $0 }
                leftoverItem = nil
            }
        }
    }

    // MARK: Sections

    private var headerSection: some View {
        Section {
            HStack(spacing: Spacing.m) {
                PlateView(foods: entry.foods, day: entry.day, breathing: false).frame(width: 76, height: 76)
                VStack(alignment: .leading, spacing: 4) {
                    Text(entry.day.formatted(.dateTime.weekday(.wide).month().day()))
                        .font(Typo.callout).foregroundStyle(Palette.ink2)
                    Picker("Meal", selection: Binding(get: { entry.meal }, set: { move(to: $0) })) {
                        ForEach(Meal.allCases) { Text($0.name).tag($0) }
                    }
                    .pickerStyle(.menu)
                    .tint(entry.meal.ink)
                }
            }
            .listRowBackground(entry.meal.color.opacity(0.3))
        }
    }

    private var skippedSection: some View {
        Section {
            Label("Marked as “didn’t eat”", systemImage: "moon.zzz")
            Button("Undo") {
                MealLog.unskip(entry, context: context)
                if entry.isDeleted { dismiss() }
            }
            Button("I did eat — add food") {
                guard MealLog.markEaten(entry, context: context) else { return }
                dismiss()
                onAddMore(entry.meal, entry.day)
            }
        }
    }

    private var descriptionSection: some View {
        Section("Description") {
            TextField("What was it like?", text: $entry.note, axis: .vertical)
                .lineLimit(1...5)
            if entry.isPhotoOnly || entry.itemCount > 0 {
                Stepper(value: $entry.itemCount, in: 0...20) {
                    LabeledContent("Food items in photo", value: "\(entry.itemCount)")
                }
            }
        }
    }

    private var foodsSection: some View {
        Section("Foods") {
            ForEach(entry.sortedFoods) { food in
                Button { editingFood = food } label: {
                    HStack(spacing: Spacing.m) {
                        GroupShapeView(group: food.nutrients.dominantGroup ?? .other, seed: food.foodID.shapeSeed, slab: false)
                            .frame(width: 26, height: 26)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(food.name).font(Typo.headline).foregroundStyle(Palette.ink)
                            Text(food.portionDescription + (food.eatenFraction < 1 ? " · ate \(((food.eatenFraction * 100)).safeInt)%" : ""))
                                .font(Typo.callout).foregroundStyle(Palette.ink2)
                        }
                        Spacer(minLength: 0)
                        Text("\(food.grams.safeInt) g").font(Typo.caption.monospacedDigit()).foregroundStyle(Palette.ink2)
                    }
                }
                .accessibilityHint("Change the portion, count or grams")
            }
            .onDelete { offsets in
                let foods = entry.sortedFoods
                for i in offsets { context.delete(foods[i]) }
                MealLog.save(context)
            }
            Button {
                dismiss()
                onAddMore(entry.meal, entry.day)
            } label: {
                Label("Add foods", systemImage: "plus")
            }
            if !entry.foods.isEmpty {
                Button { savingFavorite = true } label: {
                    Label("Save as favorite", systemImage: "star")
                }
            }
        }
    }

    private var photoSection: some View {
        Section("Photo") {
            if let data = entry.photo, let image = UIImage(data: data) {
                TaggedPhoto(image: image, foods: entry.sortedFoods)
                    .listRowInsets(EdgeInsets())
                Button { tagDrafts = []; tagging = true } label: { Label("Tag foods in this photo", systemImage: "tag") }
                Menu {
                    Button { cameraTarget = .meal } label: { Label("Take a new photo", systemImage: "camera") }
                    PhotosPicker(selection: $photoItem, matching: .images) { Label("Choose from photos", systemImage: "photo") }
                } label: { Label("Replace photo", systemImage: "arrow.triangle.2.circlepath.camera") }
                Button("Remove photo", role: .destructive) { replaceMealPhoto(with: nil); MealLog.save(context) }
            } else {
                Button { cameraTarget = .meal } label: { Label("Take a photo", systemImage: "camera") }
                PhotosPicker(selection: $photoItem, matching: .images) { Label("Choose from photos", systemImage: "photo") }
            }
        }
    }

    private var leftoversSection: some View {
        Section {
            if let data = entry.leftoverPhoto, let image = UIImage(data: data) {
                Image(uiImage: image).resizable().scaledToFit()
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .accessibilityLabel("Leftovers photo")
            }
            Menu {
                Button { cameraTarget = .leftovers } label: { Label("Take a photo", systemImage: "camera") }
                PhotosPicker(selection: $leftoverItem, matching: .images) { Label("Choose from photos", systemImage: "photo") }
                if entry.leftoverPhoto != nil {
                    Button("Remove leftovers photo", role: .destructive) { entry.leftoverPhoto = nil; MealLog.save(context) }
                }
            } label: {
                Label(entry.leftoverPhoto == nil ? "Photograph what’s left" : "Change leftovers photo", systemImage: "camera.on.rectangle")
            }

            VStack(alignment: .leading, spacing: 6) {
                LabeledContent("How much of the meal did you eat?", value: "\(((entry.eatenShare * 100)).safeInt)%")
                    .font(Typo.callout)
                Slider(value: Binding(get: { entry.eatenShare }, set: { value in
                    for food in entry.foods { food.eatenFraction = value }
                }), in: 0...1, step: 0.05) { Text("Share eaten") } onEditingChanged: { editing in
                    if !editing { MealLog.save(context) }
                }
                .tint(entry.meal.ink)
            }

            DisclosureGroup("Set it per food") {
                ForEach(entry.sortedFoods) { food in
                    LeftoverRow(food: food, tint: entry.meal.ink) { MealLog.save(context) }
                }
            }
        } header: {
            Text("Leftovers")
        } footer: {
            Text("The day’s totals count only what you ate.")
        }
    }

    private var nutritionSection: some View {
        let n = entry.nutrients
        return Section("Nutrition") {
            row("Energy", "\(n.calories.safeInt) kcal")
            ForEach(FoodGroup.plateGroups) { g in
                row(g.name, "\(format(n.amount(for: g))) \(g.unit)", shape: g)
            }
            row("Saturated fat", "\(format(n.saturatedFat)) g")
            row("Added sugars", "\(format(n.addedSugar)) g")
        }
    }

    private func row(_ title: String, _ value: String, shape: FoodGroup? = nil) -> some View {
        HStack {
            if let shape {
                SoftShape(kind: shape.shape, seed: 2).fill(shape.swatch.fill).frame(width: 16, height: 16)
            }
            Text(title).foregroundStyle(Palette.ink)
            Spacer()
            Text(value).monospacedDigit().foregroundStyle(Palette.ink2)
        }
        .font(Typo.body)
        .accessibilityElement(children: .combine)
    }

    private func format(_ v: Double) -> String { v.formatted(.number.precision(.fractionLength(0...1))) }

    // MARK: Actions

    /// The food from the bundled list, or a stand-in built from the saved snapshot.
    private func catalogFood(for food: LoggedFood) -> Food {
        database.food(id: food.foodID) ?? Food(
            id: food.foodID, name: food.name, synonyms: [], category: "", foodType: "", sizeTemplate: "", priority: 0,
            per100g: food.per100g,
            portions: food.isGrams ? [] : [Portion(label: food.portionLabel, grams: food.gramsPerUnit)])
    }

    private func currentPortion(of food: LoggedFood) -> Portion {
        if food.isGrams { return Portion.gram }
        return catalogFood(for: food).portions.first { $0.label == food.portionLabel }
            ?? Portion(label: food.portionLabel, grams: food.gramsPerUnit)
    }

    private func saveTags() {
        guard !tagDrafts.isEmpty else { return }
        MealLog.log(tagDrafts, meal: entry.meal, day: entry.day, photo: nil, method: "photoTag", context: context)
        tagDrafts = []
    }

    private func loadPhoto(_ item: PhotosPickerItem?, apply: @escaping (Data?) -> Void) {
        guard let item else { return }
        Task { @MainActor in
            if let data = try? await item.loadTransferable(type: Data.self), let image = UIImage.downsampled(from: data) {
                apply(image.mealPhotoData())
                MealLog.save(context)
            }
        }
    }

    /// A new or removed meal photo: tags were positions on the old picture, so they're cleared. The foods stay (#38).
    private func replaceMealPhoto(with data: Data?) {
        if data != entry.photo { MealLog.clearTags(of: entry) }
        entry.photo = data
    }

    private func occupant(of meal: Meal) -> MealEntry? {
        let all = (try? context.fetch(FetchDescriptor<MealEntry>())) ?? []
        return all.first { $0.meal == meal && $0.dayKey == entry.dayKey && $0 !== entry }
    }

    /// Moving to a slot that already has a meal asks first; nothing is dropped silently (#19).
    private func move(to meal: Meal) {
        guard meal != entry.meal else { return }
        if occupant(of: meal) != nil {
            pendingMove = meal
            return
        }
        entry.meal = meal
        if MealLog.save(context) { Haptics.tick() }
    }

    private var moveTitle: String {
        "\(pendingMove?.name ?? "That meal") already has something logged"
    }

    private var moveMessage: String {
        guard let meal = pendingMove, let target = occupant(of: meal) else { return "" }
        var lost: [String] = []
        if entry.photo != nil && target.photo != nil { lost.append("this meal’s photo (the \(meal.name.lowercased()) photo is kept)") }
        if entry.leftoverPhoto != nil && target.leftoverPhoto != nil { lost.append("this meal’s leftovers photo") }
        let base = "Swap moves each meal to the other’s slot and keeps everything. Combine puts the foods and notes together."
        return lost.isEmpty ? base : base + " Combining would remove " + lost.joined(separator: " and ") + "."
    }

    private func swap(with target: MealEntry) {
        let old = entry.meal
        target.meal = old
        entry.meal = pendingMove ?? entry.meal
        pendingMove = nil
        if MealLog.save(context) { Haptics.tick() }
    }

    private func combine(into target: MealEntry) {
        pendingMove = nil
        if entry.photo != nil {
            if target.photo == nil {
                MealLog.clearTags(of: target)
                target.photo = entry.photo
            } else {
                MealLog.clearTags(of: entry)  // this photo goes, so its tags would point at the wrong picture
            }
        }
        if target.leftoverPhoto == nil { target.leftoverPhoto = entry.leftoverPhoto }
        let notes = [target.note, entry.note].filter { !$0.isEmpty }
        target.note = notes.joined(separator: "\n")
        target.itemCount += entry.itemCount
        if target.method.isEmpty { target.method = entry.method }
        let moving = entry.foods
        for food in moving { food.entry = target }
        target.skipped = false
        target.loggedAt = max(target.loggedAt, entry.loggedAt)
        context.delete(entry)
        if MealLog.save(context) {
            Haptics.tick()
            dismiss()
        }
    }

    private func finish() {
        let meal = entry.meal.rawValue
        if entry.foods.isEmpty && entry.photo == nil && entry.note.isEmpty && entry.leftoverPhoto == nil && !entry.skipped {
            context.delete(entry)
        }
        guard MealLog.save(context) else { return }
        UsageLog.shared.record(.mealEdited, meal)
        dismiss()
    }
}

private struct LeftoverRow: View {
    @Bindable var food: LoggedFood
    let tint: Color
    var onCommit: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            LabeledContent(food.name.shortFoodName, value: "ate \(((food.eatenFraction * 100)).safeInt)%")
                .font(Typo.callout)
            Slider(value: $food.eatenFraction, in: 0...1, step: 0.05) { Text(food.name) } onEditingChanged: { editing in
                if !editing { onCommit() }
            }
            .tint(tint)
        }
    }
}

/// The meal photo with numbered tags where foods were tapped.
struct TaggedPhoto: View {
    let image: UIImage
    let foods: [LoggedFood]

    var body: some View {
        let tagged = foods.filter { $0.tag != nil }
        Image(uiImage: image)
            .resizable()
            .scaledToFit()
            .overlay {
                GeometryReader { geo in
                    ForEach(Array(tagged.enumerated()), id: \.element.id) { index, food in
                        if let tag = food.tag {
                            TagMarker(number: index + 1, color: (food.nutrients.dominantGroup ?? .other).swatch.fill,
                                      label: food.name.shortFoodName)
                                .position(x: tag.x * geo.size.width, y: tag.y * geo.size.height)
                        }
                    }
                }
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel("Meal photo with \(tagged.count) tagged foods")
    }
}
