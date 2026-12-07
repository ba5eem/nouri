import SwiftUI
import SwiftData

/// Profile, plan, reminders and data. Everything stays on this phone.
struct MeView: View {
    @Environment(ProfileStore.self) private var store
    @Environment(\.modelContext) private var context
    @Query private var entries: [MealEntry]

    @State private var exportURL: URL?
    @State private var confirmErase = false

    var body: some View {
        @Bindable var store = store
        NavigationStack {
            Form {
                Section {
                    HStack(spacing: Spacing.m) {
                        PipView(mood: .content, size: 60)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("\(store.targets.calories) kcal · \(store.profile.plan.label)")
                                .font(Typo.headline).foregroundStyle(Palette.ink)
                            Text(store.targets.isPersonal ? "Daily amounts based on your details." : "General amounts. Add details for amounts that fit you.")
                                .font(Typo.callout).foregroundStyle(Palette.ink2)
                        }
                    }
                }

                Section("About you") {
                    Picker("Sex", selection: $store.profile.sex) {
                        Text("Not set").tag(Sex?.none)
                        ForEach(Sex.allCases) { Text($0.label).tag(Sex?.some($0)) }
                    }
                    Stepper(value: ageBinding, in: 2...110) {
                        LabeledContent("Age", value: store.profile.age.map(String.init) ?? "Not set")
                    }
                    heightRow
                    weightRow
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
                            Picker("Baby's age", selection: $store.profile.breastfeedingStage) {
                                ForEach(BreastfeedingStage.allCases) { Text($0.label).tag($0) }
                            }
                        }
                    }
                }

                Section {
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

                Section("Nouri") {
                    Toggle("Show Pip", isOn: $store.profile.pipEnabled)
                    Picker("Units", selection: $store.profile.units) {
                        ForEach(UnitSystem.allCases) { Text($0.label).tag($0) }
                    }
                    NavigationLink("Meal reminders") { RemindersView() }
                }

                Section("Your data") {
                    Button("Export as JSON") {
                        exportURL = try? DataExport.makeFile(entries: entries, profile: store.profile)
                    }
                    if let exportURL {
                        ShareLink(item: exportURL) { Label("Share export", systemImage: "square.and.arrow.up") }
                    }
                    Button("Erase everything", role: .destructive) { confirmErase = true }
                }

                Section("About") {
                    LabeledContent("Food data", value: "USDA FNDDS")
                    LabeledContent("Daily amounts", value: "MyPlate · DGA 2020–2025")
                    LabeledContent("Typeface", value: "Bricolage Grotesque (OFL)")
                    Text("Nouri works offline. Nothing you log leaves this phone unless you export it.")
                        .font(Typo.callout).foregroundStyle(Palette.ink2)
                }
            }
            .scrollContentBackground(.hidden)
            .background(Palette.canvas)
            .navigationTitle("Me")
            .safeAreaInset(edge: .bottom) { Color.clear.frame(height: 90) }
            .confirmationDialog("Erase all meals and your profile?", isPresented: $confirmErase, titleVisibility: .visible) {
                Button("Erase everything", role: .destructive) { eraseAll() }
            } message: {
                Text("This can't be undone.")
            }
        }
    }

    private var ageBinding: Binding<Int> {
        Binding(get: { store.profile.age ?? 30 }, set: { store.profile.age = $0 })
    }

    @ViewBuilder private var heightRow: some View {
        if store.profile.units == .metric {
            Stepper(value: Binding(get: { store.profile.heightCm ?? 165 }, set: { store.profile.heightCm = $0 }), in: 60...230, step: 1) {
                LabeledContent("Height", value: store.profile.heightCm.map { "\(Int($0)) cm" } ?? "Not set")
            }
        } else {
            Stepper(value: Binding(get: { (store.profile.heightCm ?? 165) / 2.54 },
                                   set: { store.profile.heightCm = ($0 * 2.54) }), in: 24...90, step: 1) {
                LabeledContent("Height", value: store.profile.heightCm.map { cm -> String in
                    let inches = Int((cm / 2.54).rounded())
                    return "\(inches / 12) ft \(inches % 12) in"
                } ?? "Not set")
            }
        }
    }

    @ViewBuilder private var weightRow: some View {
        if store.profile.units == .metric {
            Stepper(value: Binding(get: { store.profile.weightKg ?? 65 }, set: { store.profile.weightKg = $0 }), in: 10...300, step: 1) {
                LabeledContent("Weight", value: store.profile.weightKg.map { "\(Int($0.rounded())) kg" } ?? "Not set")
            }
        } else {
            Stepper(value: Binding(get: { (store.profile.weightKg ?? 65) * 2.20462 },
                                   set: { store.profile.weightKg = $0 / 2.20462 }), in: 22...660, step: 1) {
                LabeledContent("Weight", value: store.profile.weightKg.map { "\(Int(($0 * 2.20462).rounded())) lb" } ?? "Not set")
            }
        }
    }

    private func eraseAll() {
        for entry in entries { context.delete(entry) }
        try? context.save()
        store.reset()
        ReminderScheduler.reschedule(for: store.profile)
    }
}

struct RemindersView: View {
    @Environment(ProfileStore.self) private var store

    var body: some View {
        Form {
            Section {
                ForEach(Meal.allCases) { meal in
                    ReminderRow(meal: meal)
                }
            } footer: {
                Text("Gentle nudges only. Nouri never counts missed meals.")
            }
        }
        .scrollContentBackground(.hidden)
        .background(Palette.canvas)
        .navigationTitle("Reminders")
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
        VStack(alignment: .leading) {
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
            }
        }
    }

    private func update(_ change: (inout Reminder) -> Void) {
        var r = reminder
        change(&r)
        store.profile.reminders[meal.rawValue] = r
    }
}
