import SwiftUI
import SwiftData
import PhotosUI

/// Search, describe or snap a meal. Foods collect in a small basket, then land on the plate together.
struct LogSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Environment(FoodDatabase.self) private var database
    @Query(sort: \MealEntry.loggedAt, order: .reverse) private var entries: [MealEntry]

    @State var meal: Meal
    let day: Date
    var startWithCamera: Bool = false
    var onLogged: ([LoggedFood], Meal) -> Void

    @State private var query = ""
    @State private var drafts: [DraftFood] = []
    @State private var photo: Data?
    @State private var showCamera = false
    @State private var photoItem: PhotosPickerItem?
    @State private var choosing: DraftFood?
    @State private var editingIndex: Int?
    @FocusState private var searchFocused: Bool

    private var phrases: [String] { SearchIndex.phrases(in: query) }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                mealSwitcher
                searchField
                ScrollView {
                    VStack(spacing: Spacing.l) {
                        if let photo, let image = UIImage(data: photo) {
                            photoCard(image)
                        }
                        if !drafts.isEmpty { basket }
                        if query.trimmingCharacters(in: .whitespaces).isEmpty {
                            suggestions
                        } else {
                            results
                        }
                    }
                    .padding(Spacing.screen)
                    .padding(.bottom, 100)
                }
                .scrollDismissesKeyboard(.interactively)
            }
            .background(Palette.canvas)
            .safeAreaInset(edge: .bottom) { saveBar }
            .navigationTitle(day.isToday ? "Add to today" : day.formatted(.dateTime.weekday(.wide).month().day()))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
                ToolbarItem(placement: .primaryAction) {
                    Menu {
                        Button {
                            showCamera = true
                        } label: { Label("Take a photo", systemImage: "camera") }
                        PhotosPicker(selection: $photoItem, matching: .images) {
                            Label("Choose a photo", systemImage: "photo.on.rectangle")
                        }
                    } label: {
                        Image(systemName: "camera")
                    }
                    .accessibilityLabel("Add a photo")
                }
            }
            .sheet(item: $choosing) { draft in
                PortionView(food: draft.food, portion: draft.portion, quantity: draft.quantity, meal: meal) { portion, quantity in
                    var updated = draft
                    updated.portion = portion
                    updated.quantity = quantity
                    if let editingIndex, drafts.indices.contains(editingIndex) {
                        drafts[editingIndex] = updated
                    } else {
                        withAnimation(Motion.snappy) { drafts.append(updated) }
                        Haptics.drop(amount: 0.6)
                    }
                    editingIndex = nil
                }
                .presentationDetents([.medium, .large])
            }
            .fullScreenCover(isPresented: $showCamera) {
                CameraPicker { image in photo = image.mealPhotoData() }
                    .ignoresSafeArea()
            }
            .onChange(of: photoItem) { _, item in
                guard let item else { return }
                Task { @MainActor in
                    if let data = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: data) {
                        photo = image.mealPhotoData()
                    }
                }
            }
            .onAppear {
                if startWithCamera { showCamera = true } else { searchFocused = true }
            }
        }
    }

    // MARK: Pieces

    private var mealSwitcher: some View {
        ScrollView(.horizontal) {
            HStack(spacing: Spacing.s) {
                ForEach(Meal.allCases) { m in
                    Button {
                        Haptics.tick()
                        withAnimation(Motion.snappy) { meal = m }
                    } label: {
                        HStack(spacing: 6) {
                            MealGlyph(meal: m, size: 16, color: m == meal ? m.ink : m.color)
                            Text(m.shortName)
                        }
                    }
                    .buttonStyle(ChipStyle(selected: m == meal, tint: m.color, ink: m.ink))
                    .accessibilityAddTraits(m == meal ? .isSelected : [])
                }
            }
            .padding(.horizontal, Spacing.screen)
            .padding(.vertical, Spacing.s)
        }
        .scrollIndicators(.hidden)
    }

    private var searchField: some View {
        HStack(spacing: Spacing.s) {
            Image(systemName: "magnifyingglass").foregroundStyle(Palette.ink2)
            TextField("Search or describe: eggs, toast, coffee", text: $query)
                .font(Typo.body)
                .focused($searchFocused)
                .submitLabel(.search)
                .autocorrectionDisabled()
            if !query.isEmpty {
                Button { query = "" } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(Palette.ink2)
                }
                .accessibilityLabel("Clear search")
            }
        }
        .padding(.horizontal, Spacing.m)
        .frame(minHeight: 50)
        .background(Capsule().fill(Palette.surface))
        .overlay(Capsule().strokeBorder(Palette.rim, lineWidth: 1.5))
        .padding(.horizontal, Spacing.screen)
        .padding(.bottom, Spacing.s)
    }

    private func photoCard(_ image: UIImage) -> some View {
        HStack(spacing: Spacing.m) {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
                .frame(width: 72, height: 72)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .accessibilityLabel("Meal photo")
            VStack(alignment: .leading, spacing: 2) {
                Text("Photo added").font(Typo.headline).foregroundStyle(Palette.ink)
                Text("Now add what's in it, so it reaches your plate.")
                    .font(Typo.callout).foregroundStyle(Palette.ink2)
            }
            Spacer(minLength: 0)
            Button { photo = nil } label: { Image(systemName: "xmark") }
                .foregroundStyle(Palette.ink2)
                .accessibilityLabel("Remove photo")
        }
        .padding(Spacing.m)
        .background(RoundedRectangle(cornerRadius: Spacing.corner, style: .continuous).fill(Palette.surface))
    }

    private var basket: some View {
        VStack(alignment: .leading, spacing: Spacing.s) {
            SectionLabel(text: "On this \(meal.name.lowercased())")
            ForEach(Array(drafts.enumerated()), id: \.element.id) { index, draft in
                HStack(spacing: Spacing.m) {
                    GroupShapeView(group: draft.food.group, seed: UInt64(draft.food.id))
                        .frame(width: 34, height: 34)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(draft.food.name).font(Typo.headline).foregroundStyle(Palette.ink).lineLimit(2)
                        Text("\(Fractions.format(draft.quantity)) × \(draft.portion.label)")
                            .font(Typo.callout).foregroundStyle(Palette.ink2)
                    }
                    Spacer(minLength: 0)
                    Button {
                        withAnimation(Motion.snappy) { _ = drafts.remove(at: index) }
                    } label: {
                        Image(systemName: "minus.circle.fill").font(.title3)
                    }
                    .foregroundStyle(Palette.ink2)
                    .accessibilityLabel("Remove \(draft.food.name)")
                }
                .contentShape(Rectangle())
                .onTapGesture {
                    editingIndex = index
                    choosing = draft
                }
                .accessibilityElement(children: .combine)
                .accessibilityHint("Change the portion")
            }
        }
        .padding(Spacing.m)
        .background(RoundedRectangle(cornerRadius: Spacing.corner, style: .continuous).fill(meal.color.opacity(0.35)))
    }

    @ViewBuilder private var suggestions: some View {
        if let usual = MealLog.usual(for: meal, before: day.addingTimeInterval(86_400), in: entries) {
            VStack(alignment: .leading, spacing: Spacing.s) {
                SectionLabel(text: "Your usual")
                Button {
                    for food in usual.sortedFoods { addDraft(from: food) }
                } label: {
                    HStack(spacing: Spacing.m) {
                        PlateView(foods: usual.foods, day: usual.day, breathing: false).frame(width: 44, height: 44)
                        Text(usual.summary).font(Typo.headline).foregroundStyle(Palette.ink).lineLimit(2)
                        Spacer()
                        Image(systemName: "plus.circle.fill").font(.title2).foregroundStyle(meal.ink)
                    }
                    .padding(Spacing.m)
                    .background(RoundedRectangle(cornerRadius: Spacing.corner, style: .continuous).fill(Palette.surface))
                }
                .buttonStyle(PressDownStyle())
            }
        }
        let recents = MealLog.recentFoods(in: entries)
        if !recents.isEmpty {
            VStack(alignment: .leading, spacing: Spacing.s) {
                SectionLabel(text: "Recently enjoyed")
                FlowLayout(spacing: Spacing.s) {
                    ForEach(recents) { food in
                        Button(food.name.shortFoodName) { addDraft(from: food) }
                            .buttonStyle(ChipStyle(selected: false))
                    }
                }
            }
        } else if database.isLoaded {
            VStack(spacing: Spacing.s) {
                PipView(mood: .calm, size: 64)
                Text("Type a food, or describe the whole meal with commas.")
                    .font(Typo.callout).foregroundStyle(Palette.ink2).multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
            .padding(.top, Spacing.xl)
        }
        if !database.isLoaded {
            ProgressView("Opening the pantry…").padding(.top, Spacing.xl)
        }
    }

    @ViewBuilder private var results: some View {
        let groups = phrases.count > 1 ? phrases : [query]
        ForEach(groups, id: \.self) { phrase in
            let found = database.search(phrase, limit: groups.count > 1 ? 4 : 30)
            VStack(alignment: .leading, spacing: Spacing.s) {
                if groups.count > 1 { SectionLabel(text: phrase) }
                if found.isEmpty {
                    Text("Nothing found for “\(phrase)”. Try a simpler word.")
                        .font(Typo.callout).foregroundStyle(Palette.ink2)
                }
                ForEach(found) { food in
                    FoodRow(food: food) {
                        editingIndex = nil
                        choosing = DraftFood(food: food, portion: food.defaultPortion)
                    }
                }
            }
        }
    }

    private var saveBar: some View {
        Button {
            save()
        } label: {
            HStack {
                MealGlyph(meal: meal, size: 22)
                Text(drafts.isEmpty ? "Choose a food" : "Add \(drafts.count) to \(meal.name.lowercased())")
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(SlabButtonStyle())
        .disabled(drafts.isEmpty)
        .opacity(drafts.isEmpty ? 0.5 : 1)
        .padding(.horizontal, Spacing.screen)
        .padding(.vertical, Spacing.s)
        .background(Palette.canvas.opacity(0.95))
    }

    // MARK: Actions

    private func addDraft(from logged: LoggedFood) {
        guard let food = database.food(id: logged.foodID) else { return }
        let portion = food.portions.first { $0.label == logged.portionLabel } ?? Portion(label: logged.portionLabel, grams: logged.gramsPerUnit)
        withAnimation(Motion.snappy) {
            drafts.append(DraftFood(food: food, portion: portion, quantity: logged.quantity))
        }
        Haptics.drop(amount: 0.5)
    }

    private func save() {
        guard !drafts.isEmpty else { return }
        let inserted = MealLog.log(drafts, meal: meal, day: day, photo: photo, context: context)
        dismiss()
        onLogged(inserted, meal)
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
                    Text(food.defaultPortion.label).font(Typo.caption).foregroundStyle(Palette.ink2)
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
        .accessibilityValue(food.group.name)
        .accessibilityHint("Choose a portion")
    }
}

/// Wraps chips onto several lines.
struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, rowHeight: CGFloat = 0, maxX: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > 0 && x + size.width > width {
                x = 0; y += rowHeight + spacing; rowHeight = 0
            }
            x += size.width + spacing
            maxX = max(maxX, x - spacing)
            rowHeight = max(rowHeight, size.height)
        }
        return CGSize(width: min(maxX, width), height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, rowHeight: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > bounds.minX && x + size.width > bounds.maxX {
                x = bounds.minX; y += rowHeight + spacing; rowHeight = 0
            }
            view.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}

extension String {
    /// "Egg, whole, fried" → "Egg, whole".
    var shortFoodName: String {
        let parts = split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
        return parts.prefix(2).joined(separator: ", ")
    }
}

extension Date {
    var isToday: Bool { Calendar.current.isDateInToday(self) }
}
