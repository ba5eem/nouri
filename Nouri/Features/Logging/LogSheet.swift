import SwiftUI
import SwiftData
import PhotosUI

/// Add a meal: search, describe from memory, re-log a recent meal, snap and tag a photo,
/// save a photo alone, or mark the slot as "didn't eat".
struct LogSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Environment(FoodDatabase.self) private var database
    @Query(sort: \MealEntry.loggedAt, order: .reverse) private var entries: [MealEntry]
    @Query private var favorites: [FavoriteMeal]

    @State var meal: Meal
    let day: Date
    var startWithCamera: Bool = false
    var onLogged: (MealLog.Logged, Meal) -> Void

    @State private var query = ""
    @State private var note = ""
    @State private var drafts: [DraftFood] = []
    @State private var photo: UIImage?
    @State private var showCamera = false
    @State private var photoItem: PhotosPickerItem?
    @State private var showLibrary = false
    @State private var tagging = false
    @State private var choosing: DraftFood?
    @State private var editingID: UUID?
    @State private var confirmDiscard = false
    @State private var usingFavorite: FavoriteMeal?
    @State private var savingFavorite = false
    @FocusState private var searchFocused: Bool

    private var hasWork: Bool { !drafts.isEmpty || photo != nil || !note.isEmpty }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                mealSwitcher
                SearchField(prompt: "Search: banana, oatmeal, milk", text: $query, focused: $searchFocused)
                    .padding(.horizontal, Spacing.screen)
                    .padding(.bottom, Spacing.s)
                ScrollView {
                    VStack(spacing: Spacing.l) {
                        if query.trimmingCharacters(in: .whitespaces).isEmpty {
                            quickMeals
                            if let photo { photoCard(photo) } else { photoPrompt }
                            if !drafts.isEmpty { basket }
                            describeField
                            recentFoods
                        } else {
                            if !drafts.isEmpty { basket }
                            FoodSearchResults(query: query) { food in
                                editingID = nil
                                choosing = DraftFood(food: food, portion: food.defaultPortion)
                            }
                        }
                    }
                    .padding(Spacing.screen)
                    .padding(.bottom, 100)
                }
                .scrollDismissesKeyboard(.interactively)
            }
            .background(Palette.canvas)
            .safeAreaInset(edge: .bottom) {
                // While typing with nothing chosen, the bar would only hide results above the keyboard (#101).
                if !(drafts.isEmpty && searchFocused) { saveBar }
            }
            .navigationTitle(day.isToday ? "Add to today" : day.formatted(.dateTime.weekday(.wide).month().day()))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") {
                        if hasWork { confirmDiscard = true } else { dismiss() }
                    }
                }
                ToolbarItem(placement: .primaryAction) {
                    Menu {
                        Button { showCamera = true } label: { Label("Take a photo", systemImage: "camera") }
                        Button { showLibrary = true } label: { Label("Choose a photo", systemImage: "photo.on.rectangle") }
                        if MealLog.entry(for: meal, on: day, in: entries)?.canSkip ?? true {
                            Divider()
                            Button { skip() } label: { Label("Didn’t eat \(meal.name.lowercased())", systemImage: "moon.zzz") }
                        }
                    } label: { Image(systemName: "ellipsis.circle") }
                    .accessibilityLabel("More ways to log")
                }
            }
            .keyboardDoneButton()
            .saveProblemAlert(inSheet: true)
            .interactiveDismissDisabled(hasWork)
            .confirmationDialog("Discard this \(meal.name.lowercased())?", isPresented: $confirmDiscard, titleVisibility: .visible) {
                Button("Discard", role: .destructive) { dismiss() }
                Button("Keep editing", role: .cancel) {}
            }
            .photosPicker(isPresented: $showLibrary, selection: $photoItem, matching: .images)
            .sheet(item: $usingFavorite) { favorite in
                UseFavoriteSheet(favorite: favorite) { added in
                    withAnimation(Motion.snappy) { drafts.append(contentsOf: added) }
                    Haptics.drop(amount: 0.7)
                    FavoriteStore.markUsed(favorite, context: context)
                }
            }
            .sheet(isPresented: $savingFavorite) {
                SaveFavoriteSheet(ingredients: FavoriteStore.ingredients(from: drafts),
                                  suggestedName: note.trimmingCharacters(in: .whitespacesAndNewlines))
            }
            .sheet(item: $choosing) { draft in
                NavigationStack {
                    PortionView(food: draft.food, portion: draft.portion, quantity: draft.quantity, meal: meal,
                                confirmTitle: editingID == nil ? "Add to basket" : "Update") { portion, quantity in
                        if let id = editingID, let i = drafts.firstIndex(where: { $0.id == id }) {
                            drafts[i].portion = portion
                            drafts[i].quantity = quantity
                        } else {
                            var added = draft
                            added.portion = portion
                            added.quantity = quantity
                            withAnimation(Motion.snappy) { drafts.append(added) }
                            Haptics.drop(amount: 0.6)
                            query = ""
                        }
                        editingID = nil
                        choosing = nil
                    }
                    .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { choosing = nil } } }
                }
            }
            .fullScreenCover(isPresented: $showCamera) {
                CameraPicker { image in
                    replacePhoto(with: image)
                    Task { @MainActor in
                        try? await Task.sleep(for: .milliseconds(450))
                        tagging = true
                    }
                }
                .ignoresSafeArea()
            }
            .fullScreenCover(isPresented: $tagging) {
                if let photo {
                    PhotoTagView(image: photo, meal: meal, drafts: $drafts,
                                 onPhotoOnly: { note, count in savePhotoOnly(note: note, count: count) },
                                 photoOnlyNotice: photoOnlyNotice,
                                 onRetake: {
                                     Task { @MainActor in
                                         try? await Task.sleep(for: .milliseconds(450))
                                         showCamera = true
                                     }
                                 })
                }
            }
            .onChange(of: photoItem) { _, item in
                guard let item else { return }
                Task { @MainActor in
                    if let data = try? await item.loadTransferable(type: Data.self), let image = UIImage.downsampled(from: data) {
                        replacePhoto(with: image)
                        tagging = true
                    }
                    photoItem = nil
                }
            }
            .onAppear {
                if startWithCamera {
                    if CameraPicker.isAvailable { showCamera = true } else { showLibrary = true }
                }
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
                    .accessibilityLabel(m.name)
                    .accessibilityAddTraits(m == meal ? .isSelected : [])
                }
            }
            .padding(.horizontal, Spacing.screen)
            .padding(.vertical, Spacing.s)
        }
        .scrollIndicators(.hidden)
    }

    private var photoPrompt: some View {
        HStack(spacing: Spacing.s) {
            Button { showCamera = true } label: {
                Label("Snap & tag", systemImage: "camera.fill").frame(maxWidth: .infinity)
            }
            .buttonStyle(SlabButtonStyle(fill: meal.color, slab: meal.ink.opacity(0.35), foreground: meal.ink, depth: 4))
            Button { showLibrary = true } label: {
                Label("From photos", systemImage: "photo.on.rectangle").frame(maxWidth: .infinity)
            }
            .buttonStyle(SlabButtonStyle(fill: Palette.surface, slab: Palette.rim, foreground: Palette.ink, depth: 4))
        }
    }

    private func photoCard(_ image: UIImage) -> some View {
        let tagged = drafts.filter { $0.tag != nil }
        return VStack(alignment: .leading, spacing: Spacing.s) {
            ZStack(alignment: .topTrailing) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(height: 180)
                    .frame(maxWidth: .infinity)
                    .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .accessibilityLabel("Meal photo with \(tagged.count) tags")
                Button { photo = nil; drafts.removeAll { $0.tag != nil } } label: {
                    Image(systemName: "xmark").font(.footnote.weight(.bold)).padding(8)
                        .background(Circle().fill(.black.opacity(0.5))).foregroundStyle(.white)
                }
                .padding(10)
                .accessibilityLabel("Remove photo")
            }
            Button { tagging = true } label: {
                Label(tagged.isEmpty ? "Tag the foods in this photo" : "Tag more foods (\(tagged.count) tagged)", systemImage: "tag.fill")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(SlabButtonStyle(fill: meal.color, slab: meal.ink.opacity(0.35), foreground: meal.ink, depth: 3))
        }
    }

    private var basket: some View {
        VStack(alignment: .leading, spacing: Spacing.s) {
            HStack {
                SectionLabel(text: "On this \(meal.name.lowercased())")
                PipCompanion(size: 34, cheer: drafts.count)
                Spacer(minLength: 0)
                Button { savingFavorite = true } label: {
                    Label("Save as favorite", systemImage: "star")
                        .labelStyle(.iconOnly)
                        .font(.title3)
                        .frame(width: 44, height: 44)
                }
                .foregroundStyle(meal.ink)
                .accessibilityLabel("Save as favorite")
            }
            ForEach(drafts) { draft in
                HStack(spacing: Spacing.m) {
                    GroupShapeView(group: draft.food.group, seed: draft.food.id.shapeSeed)
                        .frame(width: 34, height: 34)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(draft.food.name).font(Typo.headline).foregroundStyle(Palette.ink).lineLimit(2)
                        Text(draft.amountDescription + (draft.tag != nil ? " · tagged" : ""))
                            .font(Typo.callout).foregroundStyle(Palette.ink2)
                    }
                    Spacer(minLength: 0)
                    Button {
                        withAnimation(Motion.snappy) { drafts.removeAll { $0.id == draft.id } }
                    } label: {
                        Image(systemName: "minus.circle.fill").font(.title3)
                    }
                    .foregroundStyle(Palette.ink2)
                    .accessibilityLabel("Remove \(draft.food.name)")
                }
                .contentShape(Rectangle())
                .onTapGesture {
                    editingID = draft.id
                    choosing = draft
                }
                .accessibilityHint("Change the amount")
            }
        }
        .padding(Spacing.m)
        .background(RoundedRectangle(cornerRadius: Spacing.corner, style: .continuous).fill(meal.color.opacity(0.35)))
    }

    private var describeField: some View {
        VStack(alignment: .leading, spacing: Spacing.s) {
            SectionLabel(text: "Describe it (optional)")
            TextField("e.g. leftover pasta with a side salad", text: $note, axis: .vertical)
                .lineLimit(1...4)
                .font(Typo.body)
                .padding(Spacing.m)
                .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Palette.surface))
            if !note.isEmpty {
                Button {
                    query = note
                } label: {
                    Label("Find these foods", systemImage: "magnifyingglass")
                }
                .font(Typo.callout.weight(.semibold))
                .foregroundStyle(meal.ink)
            }
        }
    }

    /// Favorites (#71) and recent meals in one compact row of one-line chips (#74).
    /// Favorites open the servings sheet; a recent meal is added again in one tap.
    @ViewBuilder private var quickMeals: some View {
        let favoriteList = Array(FavoriteStore.ordered(favorites).prefix(12))
        let recentList = MealLog.recentMeals(in: entries)
        if !favoriteList.isEmpty || !recentList.isEmpty {
            VStack(alignment: .leading, spacing: Spacing.xs) {
                SectionLabel(text: favoriteList.isEmpty ? "Recent meals · tap to add again" : "Favorites and recent meals")
                ScrollView(.horizontal) {
                    HStack(spacing: Spacing.s) {
                        ForEach(favoriteList) { favoriteChip($0) }
                        ForEach(recentList) { recentChip($0) }
                    }
                }
                .scrollIndicators(.hidden)
            }
        }
    }

    private func favoriteChip(_ favorite: FavoriteMeal) -> some View {
        Button { usingFavorite = favorite } label: {
            HStack(spacing: 6) {
                Image(systemName: favorite.pinned ? "pin.fill" : "star.fill")
                    .font(.caption).foregroundStyle(meal.ink)
                Text(favorite.name).font(Typo.callout.weight(.semibold)).foregroundStyle(Palette.ink).lineLimit(1)
            }
            .padding(.horizontal, 14)
            .frame(minHeight: 44)
            .background(Capsule().fill(Palette.surface))
        }
        .buttonStyle(PressDownStyle())
        .accessibilityLabel("Add favorite \(favorite.name)")
        .accessibilityHint("Choose how many servings")
    }

    private func recentChip(_ entry: MealEntry) -> some View {
        Button { relog(entry) } label: {
            HStack(spacing: 6) {
                Image(systemName: "plus").font(.caption.weight(.bold)).foregroundStyle(meal.ink)
                Text(entry.summary).font(Typo.callout.weight(.semibold)).foregroundStyle(Palette.ink).lineLimit(1)
                Text(entry.day.formatted(.dateTime.weekday(.abbreviated))).font(Typo.caption).foregroundStyle(Palette.ink2)
            }
            .frame(maxWidth: 240)
            .padding(.horizontal, 14)
            .frame(minHeight: 44)
            .background(Capsule().fill(Palette.surface))
        }
        .buttonStyle(PressDownStyle())
        .accessibilityLabel("Add \(entry.summary) again as \(meal.name.lowercased())")
        .accessibilityHint("From \(entry.meal.name.lowercased()) on \(entry.day.formatted(.dateTime.weekday(.wide)))")
    }

    @ViewBuilder private var recentFoods: some View {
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
        } else if MealLog.recentMeals(in: entries).isEmpty {
            VStack(spacing: Spacing.s) {
                PipView(mood: .calm, size: 64)
                Text("Search a food, snap a photo, or describe the whole meal.")
                    .font(Typo.callout).foregroundStyle(Palette.ink2).multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
            .padding(.top, Spacing.m)
        }
    }

    private var saveBar: some View {
        Button { save() } label: {
            HStack {
                MealGlyph(meal: meal, size: 22)
                Text(saveTitle)
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(SlabButtonStyle())
        .accessibilityIdentifier("logSave")
        .disabled(drafts.isEmpty)
        .opacity(drafts.isEmpty ? 0.5 : 1)
        .padding(.horizontal, Spacing.screen)
        .padding(.vertical, Spacing.s)
        .background(Palette.canvas.opacity(0.95))
    }

    private var saveTitle: String {
        if drafts.isEmpty { return photo == nil ? "Choose a food" : "Tag a food, or save photo only (•••)" }
        return "Add \(drafts.count) to \(meal.name.lowercased())"
    }

    // MARK: Actions

    private func addDraft(from logged: LoggedFood) {
        // Personal foods and foods no longer in the list come back from the meal's own snapshot.
        let food = database.food(id: logged.foodID) ?? Food.snapshot(of: logged)
        let portion = logged.isGrams ? Portion.gram
            : (food.portions.first { $0.label == logged.portionLabel } ?? Portion(label: logged.portionLabel, grams: logged.gramsPerUnit))
        withAnimation(Motion.snappy) {
            drafts.append(DraftFood(food: food, portion: portion, quantity: logged.quantity))
        }
        Haptics.drop(amount: 0.5)
    }

    private var method: String {
        if drafts.contains(where: { $0.tag != nil }) { return "photoTag" }
        if !note.isEmpty { return "memory" }
        return "search"
    }

    /// A new picture: tags placed on the old one would point at the wrong things, so they're cleared (#38).
    private func replacePhoto(with image: UIImage) {
        if photo != nil {
            for i in drafts.indices { drafts[i].tag = nil }
        }
        photo = image
    }

    // Each save closes the sheet only once it's stored; otherwise the basket stays and an alert explains (#18).
    private func save() {
        guard !drafts.isEmpty else { return }
        guard let logged = MealLog.log(drafts, meal: meal, day: day, photo: photo?.mealPhotoData(), note: note,
                                       method: method, context: context) else { return }
        dismiss()
        onLogged(logged, meal)
    }

    /// What "Photo only" does to a meal that already has things in it (#139). Nil for an empty meal.
    private var photoOnlyNotice: String? {
        guard let existing = MealLog.entry(for: meal, on: day, in: entries),
              existing.photo != nil || !existing.foods.isEmpty || !existing.note.isEmpty else { return nil }
        var text = "This \(meal.name.lowercased()) already has things saved: its foods and note stay, and a description you add goes after the note."
        if existing.photo != nil {
            text += " This photo replaces the one saved"
            text += existing.foods.contains { $0.tag != nil } ? ", and the pins on that one are cleared." : "."
        }
        return text
    }

    private func savePhotoOnly(note: String, count: Int) {
        guard let data = photo?.mealPhotoData(),
              MealLog.logPhotoOnly(photo: data, note: note, itemCount: count, meal: meal, day: day, context: context) else { return }
        Haptics.success()
        dismiss()
    }

    private func relog(_ entry: MealEntry) {
        guard let logged = MealLog.repeatMeal(entry, as: meal, day: day, method: "recent", context: context) else { return }
        dismiss()
        onLogged(logged, meal)
    }

    private func skip() {
        guard MealLog.skip(meal, day: day, context: context) else { return }
        Haptics.tick()
        dismiss()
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
