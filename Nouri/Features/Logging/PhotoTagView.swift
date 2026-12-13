import SwiftUI

/// One photo, many foods: tap each food in the picture, find it, set the amount.
/// Or save the photo alone with a description and how many items it shows.
struct PhotoTagView: View {
    @Environment(\.dismiss) private var dismiss
    let image: UIImage
    let meal: Meal
    @Binding var drafts: [DraftFood]
    var onPhotoOnly: (String, Int) -> Void
    /// The note "Photo only" starts with, and what saving it does to a meal that already has things (#139).
    var photoOnlyNote = ""
    var photoOnlyNotice: String? = nil
    var onRetake: () -> Void

    @State private var pendingPoint: CGPoint?
    @State private var editing: DraftFood?
    @State private var showPhotoOnly = false

    private var tagged: [DraftFood] { drafts.filter { $0.tag != nil } }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                topBar
                photo
                tagList
            }
            .background(Palette.canvas)
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: Binding(get: { pendingPoint != nil }, set: { if !$0 { pendingPoint = nil } })) {
                FoodPickerSheet(meal: meal, title: "Tag \(tagged.count + 1)") { food, portion, quantity in
                    guard let point = pendingPoint else { return }
                    withAnimation(Motion.bouncy) {
                        drafts.append(DraftFood(food: food, portion: portion, quantity: quantity, tag: point))
                    }
                    Haptics.drop(amount: 0.7)
                    pendingPoint = nil
                }
            }
            .sheet(item: $editing) { draft in
                NavigationStack {
                    PortionView(food: draft.food, portion: draft.portion, quantity: draft.quantity, meal: meal, confirmTitle: "Update") { portion, quantity in
                        if let i = drafts.firstIndex(where: { $0.id == draft.id }) {
                            drafts[i].portion = portion
                            drafts[i].quantity = quantity
                        }
                        editing = nil
                    }
                    .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { editing = nil } } }
                }
                .presentationDetents([.large])
            }
            .sheet(isPresented: $showPhotoOnly) {
                PhotoOnlyForm(image: image, meal: meal, initialNote: photoOnlyNote, notice: photoOnlyNotice) { note, count in
                    showPhotoOnly = false
                    dismiss()
                    onPhotoOnly(note, count)
                }
            }
        }
    }

    /// Nouri-styled controls instead of the system toolbar.
    private var topBar: some View {
        HStack(spacing: Spacing.m) {
            Menu {
                Button { showPhotoOnly = true } label: { Label("Save photo only", systemImage: "photo") }
                Button { dismiss(); onRetake() } label: { Label("Retake", systemImage: "camera.rotate") }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(Palette.ink)
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(Palette.surface))
                    .overlay(Circle().strokeBorder(Palette.rim, lineWidth: 1.5))
            }
            .accessibilityLabel("More options")

            Spacer(minLength: 0)
            VStack(spacing: 0) {
                Text("Tag your \(meal.name.lowercased())").font(Typo.headline).foregroundStyle(Palette.ink)
                Text(tagged.isEmpty ? "Tap a food in the photo" : "\(tagged.count) tagged")
                    .font(Typo.caption).foregroundStyle(Palette.ink2)
            }
            Spacer(minLength: 0)

            Button { dismiss() } label: {
                Text("Done")
                    .font(Typo.headline)
                    .foregroundStyle(.white)
                    .padding(.horizontal, 18)
                    .frame(height: 44)
                    .background(
                        ZStack {
                            Capsule().fill(Palette.slabBlack).offset(y: 3)
                            Capsule().fill(Palette.softBlack)
                        }
                    )
            }
            .buttonStyle(PressDownStyle())
        }
        .padding(.horizontal, Spacing.screen)
        .padding(.vertical, Spacing.s)
        .background(Palette.canvas)
    }

    // Split into small pieces: as one expression this was too much for the type checker (CI, Xcode 16.4).
    private var photo: some View {
        GeometryReader { geo in
            photoCanvas(size: geo.size, rect: fittedRect(image.size, in: geo.size))
        }
        .background(Color.black.opacity(0.9))
    }

    private func photoCanvas(size: CGSize, rect: CGRect) -> some View {
        ZStack(alignment: .topLeading) {
            photoImage(size: size)
            ForEach(Array(tagged.enumerated()), id: \.element.id) { index, draft in
                tagMarker(index: index, draft: draft, rect: rect)
            }
            pendingMarker(rect: rect)
        }
        .contentShape(Rectangle())
        .onTapGesture(coordinateSpace: .local) { location in
            tap(at: location, in: rect)
        }
    }

    private func photoImage(size: CGSize) -> some View {
        Image(uiImage: image)
            .resizable()
            .scaledToFit()
            .frame(width: size.width, height: size.height)
            // VoiceOver and Switch Control can't tap a spot, so activating the photo adds a food
            // at an automatic position (#33).
            .accessibilityLabel(Text("Meal photo with \(tagged.count) tagged foods"))
            .accessibilityHint(Text("Double-tap to add a food"))
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { addWithoutPosition() }
    }

    @ViewBuilder
    private func tagMarker(index: Int, draft: DraftFood, rect: CGRect) -> some View {
        if let tag = draft.tag {
            let label: String = "Tag \(index + 1), \(draft.food.name), \(draft.amountDescription)"
            let x: CGFloat = rect.minX + tag.x * rect.width
            let y: CGFloat = rect.minY + tag.y * rect.height
            TagMarker(number: index + 1, color: draft.food.group.swatch.fill, label: draft.food.name.shortFoodName)
                .position(x: x, y: y)
                .onTapGesture { editing = draft }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(label))
                .accessibilityAddTraits(.isButton)
                .accessibilityAction { editing = draft }
                .accessibilityAction(named: Text("Remove")) { remove(draft) }
                .transition(.scale.combined(with: .opacity))
        }
    }

    @ViewBuilder
    private func pendingMarker(rect: CGRect) -> some View {
        if let p = pendingPoint {
            let x: CGFloat = rect.minX + p.x * rect.width
            let y: CGFloat = rect.minY + p.y * rect.height
            Circle().strokeBorder(.white, lineWidth: 3)
                .background(Circle().fill(meal.color.opacity(0.6)))
                .frame(width: 34, height: 34)
                .position(x: x, y: y)
        }
    }

    private func tap(at location: CGPoint, in rect: CGRect) {
        guard rect.contains(location), rect.width > 0, rect.height > 0 else { return }
        Haptics.tick()
        pendingPoint = CGPoint(x: (location.x - rect.minX) / rect.width, y: (location.y - rect.minY) / rect.height)
    }

    private var tagList: some View {
        VStack(alignment: .leading, spacing: Spacing.s) {
            if tagged.isEmpty {
                HStack(spacing: Spacing.m) {
                    Image(systemName: "hand.tap.fill").font(.title2).foregroundStyle(meal.ink)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Tap each food in the photo").font(Typo.headline).foregroundStyle(Palette.ink)
                        Text("Banana, oatmeal, milk? Tap three times, one photo is enough.")
                            .font(Typo.callout).foregroundStyle(Palette.ink2)
                    }
                }
                addButton
            } else {
                ScrollView {
                    VStack(spacing: Spacing.s) {
                        ForEach(Array(tagged.enumerated()), id: \.element.id) { index, draft in
                            HStack(spacing: Spacing.m) {
                                Button { editing = draft } label: {
                                    HStack(spacing: Spacing.m) {
                                        Text("\(index + 1)")
                                            .font(Typo.headline)
                                            .frame(width: 30, height: 30)
                                            .background(Circle().fill(draft.food.group.swatch.fill))
                                            .foregroundStyle(draft.food.group.swatch.ink)
                                        VStack(alignment: .leading, spacing: 1) {
                                            Text(draft.food.name).font(Typo.headline).foregroundStyle(Palette.ink).lineLimit(1)
                                            Text(draft.amountDescription).font(Typo.callout).foregroundStyle(Palette.ink2)
                                        }
                                        Spacer(minLength: 0)
                                    }
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel("Tag \(index + 1), \(draft.food.name), \(draft.amountDescription)")
                                .accessibilityHint("Change the amount")
                                Button { remove(draft) } label: { Image(systemName: "minus.circle.fill").font(.title3) }
                                    .foregroundStyle(Palette.ink2)
                                    .accessibilityLabel("Remove tag \(index + 1), \(draft.food.name)")
                            }
                        }
                    }
                }
                .frame(maxHeight: 190)
                HStack {
                    Text("Tap the photo to tag another food.").font(Typo.caption).foregroundStyle(Palette.ink2)
                    Spacer(minLength: 0)
                    addButton
                }
            }
        }
        .padding(Spacing.screen)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Palette.canvas)
    }

    /// Adds a food without tapping the photo; the tag goes to the next free spot on a 3×3 grid.
    private var addButton: some View {
        Button { addWithoutPosition() } label: {
            Label("Add a food", systemImage: "plus")
                .font(Typo.callout.weight(.semibold))
        }
        .buttonStyle(ChipStyle(selected: false, tint: meal.color, ink: meal.ink))
    }

    private func addWithoutPosition() {
        let n = tagged.count % 9
        Haptics.tick()
        pendingPoint = CGPoint(x: 0.25 + 0.25 * Double(n % 3), y: 0.25 + 0.25 * Double(n / 3))
    }

    private func remove(_ draft: DraftFood) {
        withAnimation(Motion.snappy) { drafts.removeAll { $0.id == draft.id } }
    }

    private func fittedRect(_ imageSize: CGSize, in box: CGSize) -> CGRect {
        guard imageSize.width > 0, imageSize.height > 0 else { return .zero }
        let scale = min(box.width / imageSize.width, box.height / imageSize.height)
        let size = CGSize(width: imageSize.width * scale, height: imageSize.height * scale)
        return CGRect(x: (box.width - size.width) / 2, y: (box.height - size.height) / 2, width: size.width, height: size.height)
    }
}

/// A numbered tag pinned on the photo.
struct TagMarker: View {
    let number: Int
    let color: Color
    var label: String? = nil

    var body: some View {
        VStack(spacing: 3) {
            Text("\(number)")
                .font(.system(size: 15, weight: .heavy, design: .rounded))
                .foregroundStyle(Palette.ink)
                .frame(width: 30, height: 30)
                .background(Circle().fill(color))
                .overlay(Circle().strokeBorder(.white, lineWidth: 2.5))
                .shadow(color: .black.opacity(0.3), radius: 3, y: 1)
            if let label {
                Text(label)
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(.black.opacity(0.55)))
                    .fixedSize()
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Tag \(number)\(label.map { ", \($0)" } ?? "")")
    }
}

/// "Photo only": a description and how many items are in the picture.
struct PhotoOnlyForm: View {
    @Environment(\.dismiss) private var dismiss
    let image: UIImage
    let meal: Meal
    var initialNote = ""
    var notice: String? = nil
    var onSave: (String, Int) -> Void

    @State private var note = ""
    @State private var count = 1

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Image(uiImage: image).resizable().scaledToFit()
                        .frame(maxHeight: 200)
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .frame(maxWidth: .infinity)
                        .accessibilityLabel("Meal photo")
                }
                Section("Describe your meal") {
                    TextField("e.g. oatmeal with banana and a glass of milk", text: $note, axis: .vertical)
                        .lineLimit(2...5)
                }
                Section {
                    Stepper(value: $count, in: 1...20) {
                        LabeledContent("Food items in photo", value: "\(count)")
                    }
                } footer: {
                    Text(notice.map { "Saved without nutrition. \($0)" } ?? "Saved without nutrition. You can tag the foods later from the Diary.")
                }
            }
            .scrollContentBackground(.hidden)
            .background(Palette.canvas)
            .navigationTitle("Photo only")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Save") { onSave(note, count) }.bold() }
            }
            .keyboardDoneButton()
            .onAppear { if note.isEmpty { note = initialNote } }
        }
    }
}
