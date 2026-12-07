import SwiftUI
import SwiftData
import PhotosUI

/// Change amounts, note leftovers, move a meal to another slot, or remove it.
struct EditMealSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Bindable var entry: MealEntry
    var onAddMore: (Meal, Date) -> Void

    @State private var confirmDelete = false
    @State private var photoItem: PhotosPickerItem?

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack(spacing: Spacing.m) {
                        PlateView(foods: entry.foods, day: entry.day, breathing: false).frame(width: 84, height: 84)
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

                Section("Foods") {
                    ForEach(entry.sortedFoods) { food in
                        FoodEditRow(food: food)
                    }
                    .onDelete { offsets in
                        let foods = entry.sortedFoods
                        for i in offsets { context.delete(foods[i]) }
                        try? context.save()
                        if entry.foods.isEmpty { deleteMeal() }
                    }
                    Button {
                        dismiss()
                        onAddMore(entry.meal, entry.day)
                    } label: {
                        Label("Add more", systemImage: "plus")
                    }
                }

                Section("Photo") {
                    if let data = entry.photo, let image = UIImage(data: data) {
                        Image(uiImage: image).resizable().scaledToFit()
                            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                            .accessibilityLabel("Meal photo")
                        Button("Remove photo", role: .destructive) { entry.photo = nil; try? context.save() }
                    } else {
                        PhotosPicker(selection: $photoItem, matching: .images) {
                            Label("Add a photo", systemImage: "photo")
                        }
                    }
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
                    Button("Done") { try? context.save(); dismiss() }
                }
            }
            .confirmationDialog("Remove this meal?", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("Remove", role: .destructive) { deleteMeal() }
            }
            .onChange(of: photoItem) { _, item in
                guard let item else { return }
                Task { @MainActor in
                    if let data = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: data) {
                        entry.photo = image.mealPhotoData()
                        try? context.save()
                    }
                }
            }
        }
    }

    private func move(to meal: Meal) {
        guard meal != entry.meal else { return }
        let all = (try? context.fetch(FetchDescriptor<MealEntry>())) ?? []
        if let target = all.first(where: { $0.meal == meal && $0.day == entry.day && $0 !== entry }) {
            for food in entry.foods { food.entry = target }
            if target.photo == nil { target.photo = entry.photo }
            context.delete(entry)
            try? context.save()
            dismiss()
        } else {
            entry.meal = meal
            try? context.save()
        }
        Haptics.tick()
    }

    private func deleteMeal() {
        context.delete(entry)
        try? context.save()
        dismiss()
    }
}

struct FoodEditRow: View {
    @Bindable var food: LoggedFood

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.s) {
            Text(food.name).font(Typo.headline).foregroundStyle(Palette.ink)
            Stepper(value: $food.quantity, in: 0.5...20, step: 0.5) {
                Text("\(Fractions.format(food.quantity)) × \(food.portionLabel)")
                    .font(Typo.callout).foregroundStyle(Palette.ink2)
            }
            HStack {
                Text("Ate").font(Typo.caption).foregroundStyle(Palette.ink2)
                Picker("Ate", selection: $food.eatenFraction) {
                    Text("¼").tag(0.25)
                    Text("½").tag(0.5)
                    Text("¾").tag(0.75)
                    Text("All").tag(1.0)
                }
                .pickerStyle(.segmented)
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel("How much was eaten")
        }
        .padding(.vertical, 4)
    }
}
