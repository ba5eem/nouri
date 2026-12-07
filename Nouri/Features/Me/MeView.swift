import SwiftUI
import SwiftData

/// Profile, plan, appearance, screens, reminders, learning and data. Everything stays on this phone.
struct MeView: View {
    @Environment(ProfileStore.self) private var store
    @Environment(\.modelContext) private var context
    @Query private var entries: [MealEntry]

    @State private var pdfURL: URL?
    @State private var jsonURL: URL?
    @State private var confirmErase = false
    @State private var passwordEntry = ""
    @State private var wrongPassword = false
    @State private var showSetPassword = false
    @State private var confirmPhotoCleanup = false

    var body: some View {
        @Bindable var store = store
        NavigationStack {
            Form {
                if store.isLocked {
                    lockedSection
                } else {
                    aboutSection(store: store)
                    planSection(store: store)
                    appSection(store: store)
                    dataSection(store: store)
                }

                if !FeatureFlags.screenToggles || store.profile.showLearn {
                    Section("Learn") {
                        NavigationLink { LearnView() } label: {
                            Label("Videos and tutorial", systemImage: "play.rectangle")
                        }
                    }
                }

                Section("About") {
                    LabeledContent("Food data", value: "USDA FNDDS")
                    LabeledContent("Daily amounts", value: "MyPlate · DGA 2020–2025")
                    Text("Nouri works offline. Nothing you log leaves this phone unless you export it.")
                        .font(Typo.callout).foregroundStyle(Palette.ink2)
                }
            }
            .scrollContentBackground(.hidden)
            .background(Palette.canvas)
            .navigationTitle("Me")
            .keyboardDoneButton()
            .safeAreaInset(edge: .top, spacing: 0) { summaryBar }
            .safeAreaInset(edge: .bottom) { Color.clear.frame(height: 90) }
            .confirmationDialog("Erase all meals and your profile?", isPresented: $confirmErase, titleVisibility: .visible) {
                Button("Erase everything", role: .destructive) { eraseAll() }
            } message: {
                Text("This can’t be undone.")
            }
            .sheet(isPresented: $showSetPassword) { SetPasswordSheet() }
            .confirmationDialog("Remove photos older than 28 days?", isPresented: $confirmPhotoCleanup, titleVisibility: .visible) {
                Button("Remove old photos", role: .destructive) {
                    PhotoCleanup.run(retentionDays: 28, context: context)
                }
            } message: {
                Text("The meals and their foods stay. Only the pictures are removed.")
            }
        }
    }

    // MARK: Sections

    /// Pinned above the form so the daily target stays in view and visibly updates as settings change (#36).
    private var summaryBar: some View {
        let targets = store.targets
        return VStack(alignment: .leading, spacing: Spacing.s) {
            HStack(spacing: Spacing.m) {
                PipCompanion(size: 44)
                VStack(alignment: .leading, spacing: 0) {
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text("About")
                            .font(Typo.callout).foregroundStyle(Palette.ink2)
                        Text(targets.calories.formatted())
                            .font(Typo.number).foregroundStyle(Palette.ink)
                            .contentTransition(.numericText(value: Double(targets.calories)))
                        Text("kcal a day")
                            .font(Typo.callout).foregroundStyle(Palette.ink2)
                    }
                    Text(targets.isPersonal
                         ? "\(store.profile.plan.label) plan, from your details"
                         : "General amounts. Add your details below.")
                        .font(Typo.caption).foregroundStyle(Palette.ink2)
                        .lineLimit(1).minimumScaleFactor(0.8)
                }
                Spacer(minLength: 0)
            }
            HStack(spacing: 6) {
                ForEach(FoodGroup.plateGroups) { group in
                    let amount = targets.amount(for: group)
                    VStack(spacing: 0) {
                        Text(Self.amountText(amount))
                            .font(Typo.headline.monospacedDigit()).foregroundStyle(group.swatch.ink)
                            .contentTransition(.numericText(value: amount))
                        Text(group == .vegetables ? "Veg" : group.name)
                            .font(Typo.caption).foregroundStyle(group.swatch.ink.opacity(0.8))
                            .lineLimit(1).minimumScaleFactor(0.7)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
                    .background(group.swatch.light.opacity(0.7), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(group.name): \(Self.amountText(amount)) \(group.unit)")
                }
            }
        }
        .padding(Spacing.m)
        .background(Palette.surface, in: RoundedRectangle(cornerRadius: Spacing.corner, style: .continuous))
        .shadow(color: .black.opacity(0.06), radius: 10, y: 4)
        .padding(.horizontal, Spacing.screen)
        .padding(.bottom, Spacing.s)
        .background(Palette.canvas.opacity(0.92))
        .animation(Motion.snappy, value: targets)
        .accessibilityElement(children: .contain)
    }

    private static func amountText(_ value: Double) -> String {
        value.rounded() == value ? String(Int(value)) : String(format: "%.1f", value)
    }

    private var lockedSection: some View {
        Section {
            Label("Settings are locked", systemImage: "lock.fill")
            SecureField("Password", text: $passwordEntry)
                .textContentType(.password)
                .submitLabel(.go)
                .onSubmit(tryUnlock)
            Button("Unlock", action: tryUnlock).bold()
            if wrongPassword {
                Text("That password didn’t match.").font(Typo.callout).foregroundStyle(Color(hex: 0xC66A00))
            }
        }
    }

    private func tryUnlock() {
        wrongPassword = !store.unlock(passwordEntry)
        if !wrongPassword { passwordEntry = ""; Haptics.success() } else { Haptics.warning() }
    }

    private func aboutSection(store: ProfileStore) -> some View {
        @Bindable var store = store
        return Section("About you") {
            Picker("Units", selection: $store.profile.units) {
                ForEach(UnitSystem.allCases) { Text($0.label).tag($0) }
            }
            Picker("Sex", selection: Binding(get: { store.profile.sex }, set: { sex in
                guard sex != store.profile.sex else { return }
                var profile = store.profile
                profile.sex = sex
                profile.lifeStage = .none
                store.profile = profile
            })) {
                Text("Not set").tag(Sex?.none)
                ForEach(Sex.allCases) { Text($0.label).tag(Sex?.some($0)) }
            }
            NumberField(title: "Age", value: Binding(
                get: { store.profile.age.map(Double.init) },
                set: { store.profile.age = $0.flatMap { Int(exactly: $0) } }
            ), range: 1...130, unit: "years", allowsDecimal: false)

            if store.profile.units == .metric {
                NumberField(title: "Height", value: $store.profile.heightCm, range: 1...333, unit: "cm", allowsDecimal: false)
                NumberField(title: "Weight", value: $store.profile.weightKg, range: 0.1...1000, unit: "kg")
            } else {
                NumberField(title: "Height, feet", value: feetBinding, range: 0...10, unit: "ft", allowsDecimal: false)
                NumberField(title: "Height, inches", value: inchesBinding, range: 0...11, unit: "in", allowsDecimal: false, prompt: "0")
                NumberField(title: "Weight", value: Binding(
                    get: { store.profile.weightKg.map { ($0 * 2.20462 * 10).rounded() / 10 } },
                    set: { store.profile.weightKg = $0.map { $0 / 2.20462 } }
                ), range: 0.1...2205, unit: "lb")
            }

            Picker("Activity", selection: $store.profile.activity) {
                ForEach(Activity.allCases) { Text($0.label).tag($0) }
            }
            if store.profile.sex == .female {
                Picker("Pregnant or breastfeeding", selection: $store.profile.lifeStage) {
                    ForEach(LifeStage.allCases) { Text($0.label).tag($0) }
                }
                if store.profile.lifeStage == .pregnant {
                    Picker("Trimester", selection: $store.profile.trimester) {
                        ForEach(Trimester.allCases) { Text($0.label).tag($0) }
                    }
                } else if store.profile.lifeStage == .breastfeeding {
                    Picker("Baby’s age", selection: $store.profile.breastfeedingStage) {
                        ForEach(BreastfeedingStage.allCases) { Text($0.label).tag($0) }
                    }
                }
            }
        }
    }

    private var totalInches: Double? { store.profile.heightCm.map { ($0 / 2.54).rounded() } }

    private var feetBinding: Binding<Double?> {
        Binding(get: { totalInches.map { floor($0 / 12) } }, set: { feet in
            let inches = totalInches.map { $0.truncatingRemainder(dividingBy: 12) } ?? 0
            store.profile.heightCm = feet.map { ($0 * 12 + inches) * 2.54 }
        })
    }

    private var inchesBinding: Binding<Double?> {
        Binding(get: { totalInches.map { $0.truncatingRemainder(dividingBy: 12) } }, set: { inches in
            let feet = totalInches.map { floor($0 / 12) } ?? 5
            store.profile.heightCm = (feet * 12 + min(11, inches ?? 0)) * 2.54
        })
    }

    private func planSection(store: ProfileStore) -> some View {
        @Bindable var store = store
        return Section {
            Picker("Eating pattern", selection: $store.profile.plan) {
                ForEach(EatingPlan.allCases) { Text($0.label).tag($0) }
            }
            Picker("Weight", selection: $store.profile.weightGoal) {
                ForEach(WeightGoal.allCases) { Text($0.label).tag($0) }
            }
        } header: {
            Text("Plan")
        } footer: {
            Text("Lose or gain adjusts the estimate by 500 kcal a day. Talk to a health professional before big changes.")
        }
    }

    private func appSection(store: ProfileStore) -> some View {
        @Bindable var store = store
        return Group {
            Section("Look and feel") {
                Picker("Appearance", selection: $store.profile.appearance) {
                    ForEach(Appearance.allCases) { Text($0.label).tag($0) }
                }
                Toggle("Show Pip", isOn: $store.profile.pipEnabled)
            }
            if FeatureFlags.screenToggles {
                Section {
                    Toggle("Insights", isOn: $store.profile.showInsights)
                    Toggle("Learn (videos)", isOn: $store.profile.showLearn)
                } header: {
                    Text("Screens")
                } footer: {
                    Text("Hide screens you don’t need. Nothing is deleted.")
                }
            }
            Section {
                NavigationLink("Meal reminders") { RemindersView() }
            }
            Section {
                LabeledContent("Meal photos", value: photoSummary)
                Toggle("Remove photos after 28 days", isOn: $store.profile.autoRemoveOldPhotos)
                Button("Remove photos older than 28 days…", role: .destructive) { confirmPhotoCleanup = true }
            } header: {
                Text("Photos")
            } footer: {
                Text("Photos are kept until you choose otherwise. They’re made smaller when saved, and removing them never removes the meal.")
            }
            Section {
                if store.lockHash == nil {
                    Button { showSetPassword = true } label: { Label("Set a settings password", systemImage: "lock") }
                } else {
                    Button { showSetPassword = true } label: { Label("Change password", systemImage: "lock.rotation") }
                    Button("Lock now") { store.isUnlocked = false }
                    Button("Remove password", role: .destructive) { store.removePassword() }
                }
            } header: {
                Text("Settings lock")
            } footer: {
                Text("With a password, your profile, settings and data need it to open.")
            }
        }
    }

    private func dataSection(store: ProfileStore) -> some View {
        Section("Your data") {
            Button { pdfURL = try? PDFExport.makeFile(entries: entries, targets: store.targets) } label: {
                Label("Export meal history (PDF)", systemImage: "doc.richtext")
            }
            if let pdfURL {
                ShareLink(item: pdfURL) { Label("Share PDF", systemImage: "square.and.arrow.up") }
            }
            Button {
                jsonURL = try? DataExport.makeFile(entries: entries, profile: store.profile)
                UsageLog.shared.record(.export, "json")
            } label: {
                Label("Export everything (JSON)", systemImage: "curlybraces")
            }
            if let jsonURL {
                ShareLink(item: jsonURL) { Label("Share JSON", systemImage: "square.and.arrow.up") }
            }
            NavigationLink { UsageDashboard() } label: { Label("Usage log", systemImage: "chart.bar.xaxis") }
            Button("Erase everything", role: .destructive) { confirmErase = true }
        }
    }

    private var photoSummary: String {
        let photos = entries.flatMap { [$0.photo, $0.leftoverPhoto].compactMap { $0 } }
        let bytes = photos.reduce(0) { $0 + $1.count }
        let size = ByteCountFormatter.string(fromByteCount: Int64(bytes), countStyle: .file)
        return photos.isEmpty ? "None yet" : "\(photos.count) · \(size)"
    }

    private func eraseAll() {
        for entry in entries { context.delete(entry) }
        MealLog.save(context)
        UsageLog.shared.clear()
        store.reset()
        ReminderScheduler.reschedule(for: store.profile)
    }
}

/// Set or change the settings password.
struct SetPasswordSheet: View {
    @Environment(ProfileStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var first = ""
    @State private var second = ""

    private var valid: Bool { first.count >= 4 && first == second }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    SecureField("New password", text: $first).textContentType(.newPassword)
                    SecureField("Repeat password", text: $second).textContentType(.newPassword)
                } footer: {
                    Text(first.count < 4 ? "At least 4 characters." : (first == second ? "Ready." : "The two don’t match yet."))
                }
            }
            .navigationTitle("Settings password")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { store.setPassword(first); dismiss() }.disabled(!valid).bold()
                }
            }
        }
        .presentationDetents([.medium])
    }
}

struct RemindersView: View {
    @Environment(ProfileStore.self) private var store

    var body: some View {
        Form {
            ForEach(Meal.allCases) { meal in
                ReminderRow(meal: meal)
            }
            Section {
            } footer: {
                Text("Gentle nudges only. Reminders arrive even when Nouri is closed, and never count missed meals.")
            }
        }
        .scrollContentBackground(.hidden)
        .background(Palette.canvas)
        .navigationTitle("Reminders")
        .keyboardDoneButton()
        .onChange(of: store.profile.reminders) { _, _ in
            ReminderScheduler.reschedule(for: store.profile)
        }
    }
}

private struct ReminderRow: View {
    @Environment(ProfileStore.self) private var store
    let meal: Meal

    private var reminder: Reminder { store.profile.reminder(for: meal) }

    var body: some View {
        Section {
            Toggle(isOn: Binding(get: { reminder.enabled }, set: { on in
                update { $0.enabled = on }
                if on { Task { _ = await ReminderScheduler.requestPermission() } }
            })) {
                Label { Text(meal.name) } icon: { MealGlyph(meal: meal, size: 20) }
            }
            if reminder.enabled {
                DatePicker("Time", selection: Binding(get: {
                    Calendar.current.date(bySettingHour: reminder.hour, minute: reminder.minute, second: 0, of: .now) ?? .now
                }, set: { date in
                    let c = Calendar.current.dateComponents([.hour, .minute], from: date)
                    update { $0.hour = c.hour ?? 8; $0.minute = c.minute ?? 0 }
                }), displayedComponents: .hourAndMinute)
                TextField("Message", text: Binding(get: { reminder.message }, set: { text in update { $0.message = text } }))
            }
        }
    }

    private func update(_ change: (inout Reminder) -> Void) {
        var r = reminder
        change(&r)
        store.profile.reminders[meal.rawValue] = r
    }
}
