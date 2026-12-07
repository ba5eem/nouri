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
            .confirmationDialog("Remove this meal?", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("Remove", role: .destructive) {
                    MealLog.delete(entry, context: context)
                    dismiss()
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
                    if target == .meal { entry.photo = data } else { entry.leftoverPhoto = data }
                    MealLog.save(context)
                }
                .ignoresSafeArea()
            }
            .fullScreenCover(isPresented: $tagging, onDismiss: saveTags) {
                if let data = entry.photo, let image = UIImage(data: data) {
                    PhotoTagView(image: image, meal: entry.meal, drafts: $tagDrafts,
                                 onPhotoOnly: { note, count in
                                     entry.note = note
                                     entry.itemCount = count
                                     MealLog.save(context)
                                 },
                                 onRetake: { cameraTarget = .meal })
                }
            }
            .onChange(of: photoItem) { _, item in
                loadPhoto(item) { entry.photo = $0 }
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
                entry.skipped = false
                MealLog.save(context)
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
                        GroupShapeView(group: food.nutrients.dominantGroup ?? .other, seed: UInt64(food.foodID), slab: false)
                            .frame(width: 26, height: 26)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(food.name).font(Typo.headline).foregroundStyle(Palette.ink)
                            Text(food.portionDescription + (food.eatenFraction < 1 ? " · ate \(Int((food.eatenFraction * 100).rounded()))%" : ""))
                                .font(Typo.callout).foregroundStyle(Palette.ink2)
                        }
                        Spacer(minLength: 0)
                        Text("\(Int(food.grams.rounded())) g").font(Typo.caption.monospacedDigit()).foregroundStyle(Palette.ink2)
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
                Button("Remove photo", role: .destructive) { entry.photo = nil; MealLog.save(context) }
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
                LabeledContent("How much of the meal did you eat?", value: "\(Int((entry.eatenShare * 100).rounded()))%")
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
            row("Energy", "\(Int(n.calories.rounded())) kcal")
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
            if let data = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: data) {
                apply(image.mealPhotoData())
                MealLog.save(context)
            }
        }
    }

    private func move(to meal: Meal) {
        guard meal != entry.meal else { return }
        let all = (try? context.fetch(FetchDescriptor<MealEntry>())) ?? []
        if let target = all.first(where: { $0.meal == meal && $0.day == entry.day && $0 !== entry }) {
            for food in entry.foods { food.entry = target }
            if target.photo == nil { target.photo = entry.photo }
            if target.note.isEmpty { target.note = entry.note }
            target.skipped = false
            context.delete(entry)
            MealLog.save(context)
            dismiss()
        } else {
            entry.meal = meal
            MealLog.save(context)
        }
        Haptics.tick()
    }

    private func finish() {
        MealLog.save(context)
        UsageLog.shared.record(.mealEdited, entry.meal.rawValue)
        if entry.foods.isEmpty && entry.photo == nil && entry.note.isEmpty && !entry.skipped {
            context.delete(entry)
            MealLog.save(context)
        }
        dismiss()
    }
}

private struct LeftoverRow: View {
    @Bindable var food: LoggedFood
    let tint: Color
    var onCommit: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            LabeledContent(food.name.shortFoodName, value: "ate \(Int((food.eatenFraction * 100).rounded()))%")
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
