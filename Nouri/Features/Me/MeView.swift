import SwiftUI
import SwiftData

/// Profile, plan, appearance, screens, reminders, learning and data. Everything stays on this phone.
struct MeView: View {
    @Environment(ProfileStore.self) private var store
    @Environment(\.modelContext) private var context
    @Query private var entries: [MealEntry]
    @Query private var waterSips: [WaterSip]
    @Query private var favorites: [FavoriteMeal]
    @Query private var myFoods: [PersonalFood]

    @State private var pdfURL: URL?
    @State private var sharingBackup: SharedFile?
    @State private var backupStatus: String?
    @State private var confirmErase = false
    @State private var passwordEntry = ""
    @State private var wrongPassword = false
    @State private var unlockWait: Date?
    @State private var showSetPassword = false
    @State private var confirmPhotoCleanup = false
    @State private var eraseProblem = false
    /// Which profile number field has the keyboard, so Next can move down the list (#104).
    @FocusState private var profileField: String?
    @State private var keyboard = KeyboardObserver.shared

    private var profileFieldOrder: [String] {
        store.profile.units == .metric ? ["age", "height", "weight"] : ["age", "feet", "inches", "weight"]
    }

    private var nextProfileField: String? {
        guard let current = profileField, let index = profileFieldOrder.firstIndex(of: current),
              index + 1 < profileFieldOrder.count else { return nil }
        return profileFieldOrder[index + 1]
    }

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
                    NavigationLink { AboutNouriView() } label: { Label("About Nouri", systemImage: "info.circle") }
                    NavigationLink { PrivacyView() } label: { Label("Privacy", systemImage: "hand.raised") }
                    Text("Free, no ads, no tracking, open source. Nouri works offline, and nothing you log leaves this phone unless you export it.")
                        .font(Typo.callout).foregroundStyle(Palette.ink2)
                }

                // Plain-language disclaimer, always the last thing in Me (#115).
                Section(HealthDisclaimer.title) {
                    Text(HealthDisclaimer.text)
                        .font(Typo.caption).foregroundStyle(Palette.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .scrollContentBackground(.hidden)
            .background(Palette.canvas)
            .navigationTitle("Me")
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    if let next = nextProfileField {
                        Button("Next") { profileField = next }
                    }
                    Button("Done") {
                        profileField = nil
                        Keyboard.hide()
                    }
                    .fontWeight(.bold)
                }
            }
            .safeAreaInset(edge: .top, spacing: 0) { summaryBar }
            .safeAreaInset(edge: .bottom) { Color.clear.frame(height: keyboard.isVisible ? 0 : 90) }
            .confirmationDialog("Erase all meals, water, favorites, My foods and your profile?", isPresented: $confirmErase, titleVisibility: .visible) {
                Button("Erase everything", role: .destructive) { eraseAll() }
            } message: {
                Text("This can’t be undone.")
            }
            .sheet(isPresented: $showSetPassword) { SetPasswordSheet() }
            .sheet(item: $sharingBackup) { file in
                ActivityShareSheet(url: file.url) { completed, activity in
                    finishedSharing(completed: completed, activity: activity, store: store)
                }
                .presentationDetents([.medium, .large])
            }
            .alert("Some exported files couldn’t be removed", isPresented: $eraseProblem) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("Your meals and profile were erased. Restarting your iPhone clears the remaining temporary files.")
            }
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
                    // One line when it fits; at large text it wraps as a sentence instead of splitting words (#100).
                    ViewThatFits(in: .horizontal) {
                        HStack(alignment: .firstTextBaseline, spacing: 4) {
                            Text("About")
                                .font(Typo.callout).foregroundStyle(Palette.ink2)
                            Text(targets.calories.formatted())
                                .font(Typo.number).foregroundStyle(Palette.ink)
                                .contentTransition(.numericText(value: Double(targets.calories)))
                            Text("kcal a day")
                                .font(Typo.callout).foregroundStyle(Palette.ink2)
                        }
                        .fixedSize()
                        (Text("About ").font(Typo.callout).foregroundStyle(Palette.ink2)
                         + Text(targets.calories.formatted()).font(Typo.number).foregroundStyle(Palette.ink)
                         + Text(" kcal a day").font(Typo.callout).foregroundStyle(Palette.ink2))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Text(targets.isPersonal
                         ? "\(store.profile.plan.label) plan, from your details"
                         : "General amounts. Add your details below.")
                        .font(Typo.caption).foregroundStyle(Palette.ink2)
                        .lineLimit(3).minimumScaleFactor(0.8)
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
            if let wait = unlockWait, wait > .now {
                Text("Too many tries. Try again after \(wait.formatted(date: .omitted, time: .shortened)).")
                    .font(Typo.callout).foregroundStyle(Color(hex: 0xC66A00))
            } else if wrongPassword {
                Text("That password didn’t match.").font(Typo.callout).foregroundStyle(Color(hex: 0xC66A00))
            }
        }
    }

    private func tryUnlock() {
        switch store.attemptUnlock(passwordEntry) {
        case .unlocked:
            wrongPassword = false
            unlockWait = nil
            passwordEntry = ""
            Haptics.success()
        case .wrong:
            wrongPassword = true
            unlockWait = store.retryAfter
            Haptics.warning()
        case .waitUntil(let date):
            unlockWait = date
            Haptics.warning()
        }
    }

    private func aboutSection(store: ProfileStore) -> some View {
        @Bindable var store = store
        return Section {
            Picker("Units", selection: $store.profile.units) {
                ForEach(UnitSystem.allCases) { Text($0.label).tag($0) }
            }
            Picker("Sex", selection: Binding(get: { store.profile.sex }, set: { newSex in
                store.profile.sex = newSex
                // Pregnancy and breastfeeding only apply to the female profile; don't leave a hidden value behind (#35).
                if newSex != .female { store.profile.lifeStage = .none }
            })) {
                Text("Not set").tag(Sex?.none)
                ForEach(Sex.allCases) { Text($0.label).tag(Sex?.some($0)) }
            }
            NumberField(title: "Age", value: Binding(
                get: { store.profile.age.map(Double.init) },
                set: { store.profile.age = $0.map { $0.safeInt } }
            ), unit: "years", allowsDecimal: false, range: ProfileLimits.age, focusID: "age", sharedFocus: $profileField)

            if store.profile.units == .metric {
                NumberField(title: "Height", value: $store.profile.heightCm, unit: "cm", allowsDecimal: false,
                            range: ProfileLimits.heightCm, focusID: "height", sharedFocus: $profileField)
                NumberField(title: "Weight", value: $store.profile.weightKg, unit: "kg", range: ProfileLimits.weightKg,
                            focusID: "weight", sharedFocus: $profileField)
            } else {
                NumberField(title: "Height, feet", value: feetBinding, unit: "ft", allowsDecimal: false, range: 1...8,
                            focusID: "feet", sharedFocus: $profileField)
                NumberField(title: "Height, inches", value: inchesBinding, unit: "in", allowsDecimal: false, prompt: "0",
                            range: 0...11, focusID: "inches", sharedFocus: $profileField)
                NumberField(title: "Weight", value: Binding(
                    get: { store.profile.weightKg.map { ($0 * 2.20462 * 10).rounded() / 10 } },
                    set: { store.profile.weightKg = $0.map { $0 / 2.20462 } }
                ), unit: "lb", range: (ProfileLimits.weightKg.lowerBound * 2.20462).rounded()...(ProfileLimits.weightKg.upperBound * 2.20462).rounded(),
                   focusID: "weight", sharedFocus: $profileField)
            }

            Picker("Activity", selection: $store.profile.activity) {
                ForEach(Activity.allCases) { Text($0.label).tag($0) }
            }
            if store.profile.sex == .female && (store.profile.age.map { (18...60).contains($0) } ?? true) {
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
        } header: {
            Text("About you")
        } footer: {
            // Where the number comes from, in plain words (#105).
            Text("\(store.profile.activity.label): \(store.profile.activity.example)\n\nDaily energy is estimated with the National Academies’ 2023 equations for adults (Dietary Reference Intakes for Energy), from your age, sex, height, weight and activity. At 18, the 2005 equations are used. Nouri is for adults 18 and older. It’s an estimate: real needs can differ by a few hundred kcal either way.")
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
            Picker("Eating window", selection: $store.profile.eatingWindow) {
                ForEach(EatingWindow.allCases) { Text($0.label).tag($0) }
            }
            if store.profile.eatingWindow != .off {
                Picker("Opens at", selection: $store.profile.eatingWindowStartHour) {
                    ForEach(0..<24, id: \.self) { hour in Text(EatingWindowClock.hourText(hour)).tag(hour) }
                }
            }
        } header: {
            Text("Plan")
        } footer: {
            Text("\(store.profile.plan.summary)\n\nThe eating window is for intermittent fasting. It works with any pattern, doesn’t change your amounts, and only shows on Today as a reminder. Lose or gain adjusts the estimate by 500 kcal a day. Talk to a health professional before big changes.")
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
                if store.profile.pipEnabled {
                    Toggle("Pip daydreams", isOn: $store.profile.pipDaydreams)
                    PipLookPicker(character: $store.profile.pipCharacter, color: $store.profile.pipColor)
                }
                Toggle("Haptics", isOn: $store.profile.hapticsEnabled)
            }
            Section {
                Toggle("Show water", isOn: $store.profile.showWater)
                Toggle("Simpler Today", isOn: $store.profile.simpleToday)
                Picker("Week starts on", selection: $store.profile.weekStart) {
                    ForEach(WeekStart.allCases) { Text($0.label).tag($0) }
                }
            } header: {
                Text("Today and Diary")
            } footer: {
                Text("Simpler Today hides the usual-meal chips and hints, leaving the plate and the add button. Hiding water keeps what you’ve noted.")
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
            Section("Food") {
                NavigationLink { FavoritesView() } label: { Label("Favorites and recipes", systemImage: "star") }
                NavigationLink { PersonalFoodsView() } label: { Label("My foods", systemImage: "square.and.pencil") }
            }
            Section {
                NavigationLink("Meal and water reminders") { RemindersView() }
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
                if !store.hasPassword {
                    Button { showSetPassword = true } label: { Label("Set a settings password", systemImage: "lock") }
                } else {
                    Button { showSetPassword = true } label: { Label("Change password", systemImage: "lock.rotation") }
                    Button("Lock now") { store.isUnlocked = false }
                    Button("Remove password", role: .destructive) { store.removePassword() }
                }
            } header: {
                Text("Settings lock")
            } footer: {
                Text("Keeps others from changing your profile and settings or exporting from them on this phone. It doesn’t encrypt your diary, which Today and Diary still show; use your iPhone passcode for that.")
            }
        }
    }

    private func dataSection(store: ProfileStore) -> some View {
        @Bindable var store = store
        return Section("Your data") {
            if store.profile.needsBackupNudge(hasMeals: !entries.isEmpty) {
                backupCard(store: store)
            }
            Button { pdfURL = try? PDFExport.makeFile(entries: entries, targets: store.targets) } label: {
                Label("Export meal history (PDF)", systemImage: "doc.richtext")
            }
            if let pdfURL {
                ShareLink(item: pdfURL) { Label("Share PDF", systemImage: "square.and.arrow.up") }
            }
            Button {
                exportJSON(store: store)
            } label: {
                Label("Export everything (JSON)", systemImage: "curlybraces")
            }
            Text("The JSON has every meal with its foods, notes, tags and photos, water, favorites, My foods and your profile, so anyone you give it to can read them. The usage log isn’t included. Restore it here or on a new phone.")
                .font(Typo.caption).foregroundStyle(Palette.ink2)
            if let backupStatus {
                Text(backupStatus).font(Typo.caption).foregroundStyle(Palette.ink)
            }
            RestoreButton()
            Toggle("Backup reminders", isOn: $store.profile.backupReminders)
            NavigationLink { UsageDashboard() } label: { Label("Usage log", systemImage: "chart.bar.xaxis") }
            Button("Erase everything", role: .destructive) { confirmErase = true }
        }
    }

    /// Prepares the file and opens the share sheet. Only a finished share counts as a backup (#81).
    private func exportJSON(store: ProfileStore) {
        guard let url = try? DataExport.makeFile(entries: entries, water: waterSips, favorites: favorites, myFoods: myFoods,
                                                 profile: store.profile) else {
            backupStatus = "The backup file couldn’t be made. Nothing was shared; try again in a moment."
            return
        }
        UsageLog.shared.record(.export, "json")
        backupStatus = nil
        sharingBackup = SharedFile(url: url)
    }

    private func finishedSharing(completed: Bool, activity: UIActivity.ActivityType?, store: ProfileStore) {
        if completed { store.profile.lastBackupAt = .now }
        backupStatus = BackupShare.message(completed: completed, activity: activity)
        sharingBackup = nil
    }

    /// A gentle nudge to keep a copy, since everything lives on this phone (#62).
    private func backupCard(store: ProfileStore) -> some View {
        VStack(alignment: .leading, spacing: Spacing.s) {
            Label("Keep a copy somewhere safe?", systemImage: "externaldrive.badge.icloud")
                .font(Typo.headline).foregroundStyle(Palette.ink)
            Text(store.profile.lastBackupAt == nil
                 ? "Your meals live only on this phone. A JSON export you save to Files or iCloud keeps them safe."
                 : "It’s been a while since your last export. A fresh copy keeps your newest meals safe.")
                .font(Typo.callout).foregroundStyle(Palette.ink2)
            HStack {
                Button("Export now") { exportJSON(store: store) }
                    .buttonStyle(.borderedProminent)
                Button("Not now") { store.profile.backupNudgeSnoozedAt = .now }
                    .buttonStyle(.bordered)
            }
            .font(Typo.callout.weight(.semibold))
        }
        .padding(.vertical, Spacing.xs)
    }

    private var photoSummary: String {
        let photos = entries.flatMap { [$0.photo, $0.leftoverPhoto].compactMap { $0 } }
        let bytes = photos.reduce(0) { $0 + $1.count }
        let size = ByteCountFormatter.string(fromByteCount: Int64(bytes), countStyle: .file)
        return photos.isEmpty ? "None yet" : "\(photos.count) · \(size)"
    }

    private func eraseAll() {
        for entry in entries { context.delete(entry) }
        for sip in waterSips { context.delete(sip) }
        for favorite in favorites { context.delete(favorite) }
        for food in myFoods { context.delete(food) }
        guard MealLog.save(context) else { return }
        // Exported copies made in the app go too, along with their share buttons (#24).
        pdfURL = nil
        sharingBackup = nil
        backupStatus = nil
        let filesRemoved = ExportFiles.removeAll()
        UsageLog.shared.clear()
        store.reset()
        ReminderScheduler.refresh(for: store.profile)
        if !filesRemoved { eraseProblem = true }
    }
}

/// Set or change the settings password.
struct SetPasswordSheet: View {
    @Environment(ProfileStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var first = ""
    @State private var second = ""
    @State private var saveFailed = false

    private var valid: Bool { first.count >= 4 && first == second }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    SecureField("New password", text: $first).textContentType(.newPassword)
                    SecureField("Repeat password", text: $second).textContentType(.newPassword)
                } footer: {
                    Text(saveFailed ? "Couldn’t save the password. Please try again."
                         : first.count < 4 ? "At least 4 characters." : (first == second ? "Ready." : "The two don’t match yet."))
                }
            }
            .navigationTitle("Settings password")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        if store.setPassword(first) { dismiss() } else { saveFailed = true }
                    }.disabled(!valid).bold()
                }
            }
        }
        .presentationDetents([.medium])
    }
}

struct RemindersView: View {
    @Environment(ProfileStore.self) private var store
    @Environment(\.scenePhase) private var scenePhase
    @State private var permission: ReminderScheduler.Permission = .notAsked
    @State private var failed: [Meal] = []

    private var anyEnabled: Bool {
        store.profile.waterReminders || Meal.allCases.contains { store.profile.reminder(for: $0).enabled }
    }

    var body: some View {
        Form {
            if permission == .denied {
                Section {
                    Label("Notifications are off for Nouri", systemImage: "bell.slash")
                        .font(Typo.headline)
                    Text(anyEnabled ? "Your reminders are saved but won’t arrive until notifications are allowed."
                                    : "Allow notifications in Settings to turn on reminders.")
                        .font(Typo.callout).foregroundStyle(Palette.ink2)
                    Button("Open Settings") { ReminderScheduler.openSettings() }
                }
            }
            Section {
                Toggle(isOn: Binding(get: { store.profile.remindersPaused }, set: { store.profile.remindersPaused = $0 })) {
                    Label("Pause all reminders", systemImage: "pause.circle")
                }
            } footer: {
                Text(store.profile.remindersPaused ? "Paused. Every reminder keeps its time and message for when you’re back."
                                                   : "For weekends or trips. Nothing you’ve set is lost.")
            }
            if !failed.isEmpty {
                Section {
                    Text("Couldn’t set the \(failed.map { $0.name.lowercased() }.joined(separator: ", ")) reminder. Try turning it off and on again.")
                        .font(Typo.callout).foregroundStyle(Color(hex: 0xC66A00))
                }
            }
            Section {
                Toggle(isOn: Binding(get: { store.profile.waterReminders && permission != .denied }, set: { on in
                    guard on else { store.profile.waterReminders = false; return }
                    Task { @MainActor in
                        if await ReminderScheduler.requestPermission() {
                            permission = .allowed
                            store.profile.waterReminders = true
                        } else {
                            permission = .denied
                            Haptics.warning()
                        }
                    }
                })) {
                    Label("Water breaks", systemImage: "drop.fill")
                }
                if store.profile.waterReminders && permission != .denied {
                    Picker("How often", selection: Binding(get: { store.profile.waterReminderCount },
                                                           set: { store.profile.waterReminderCount = $0 })) {
                        ForEach([2, 4, 6], id: \.self) { Text("\($0) a day").tag($0) }
                    }
                    .pickerStyle(.segmented)
                    DatePicker("From", selection: minuteBinding(\.waterFromMinute), displayedComponents: .hourAndMinute)
                    DatePicker("Until", selection: minuteBinding(\.waterUntilMinute), displayedComponents: .hourAndMinute)
                }
            } footer: {
                Text(waterFooter)
            }
            ForEach(Meal.allCases) { meal in
                ReminderRow(meal: meal, allowed: permission != .denied, onPermission: { permission = $0 })
            }
            Section {
            } footer: {
                Text("Gentle nudges only. Reminders arrive even when Nouri is closed, and never count missed meals.")
            }
        }
        .scrollContentBackground(.hidden)
        // Keep the last footer clear of the floating tab bar (issue #52).
        .contentMargins(.bottom, 96, for: .scrollContent)
        .background(Palette.canvas)
        .navigationTitle("Reminders")
        .keyboardDoneButton()
        .task { await refresh() }
        .onChange(of: scenePhase) { _, phase in
            // Coming back from Settings, or after notifications were turned off there.
            if phase == .active { Task { await refresh() } }
        }
        .onChange(of: store.profile.reminders) { _, _ in
            Task { failed = await ReminderScheduler.reschedule(for: store.profile) }
        }
        .onChange(of: waterSettings) { _, _ in
            Task { failed = await ReminderScheduler.reschedule(for: store.profile) }
        }
    }

    /// Anything that changes what gets scheduled, apart from the meal reminders themselves.
    private var waterSettings: [Int] {
        let p = store.profile
        return [p.waterReminders ? 1 : 0, p.waterReminderCount, p.waterFromMinute, p.waterUntilMinute, p.remindersPaused ? 1 : 0]
    }

    private var waterFooter: String {
        guard store.profile.waterReminders else {
            return "Silly little water nudges through the day, each with a different joke."
        }
        let times = store.profile.waterTimes.compactMap { t in
            Calendar.current.date(bySettingHour: t.hour, minute: t.minute, second: 0, of: .now)?
                .formatted(date: .omitted, time: .shortened)
        }
        return "Every day at \(times.formatted(.list(type: .and))), each with a different joke. They keep coming whether or not you open Nouri."
    }

    private func minuteBinding(_ key: WritableKeyPath<Profile, Int>) -> Binding<Date> {
        Binding(get: {
            let m = store.profile[keyPath: key]
            return Calendar.current.date(bySettingHour: m / 60, minute: m % 60, second: 0, of: .now) ?? .now
        }, set: { date in
            let c = Calendar.current.dateComponents([.hour, .minute], from: date)
            store.profile[keyPath: key] = (c.hour ?? 0) * 60 + (c.minute ?? 0)
        })
    }

    private func refresh() async {
        permission = await ReminderScheduler.permission()
        if permission == .allowed && anyEnabled {
            failed = await ReminderScheduler.reschedule(for: store.profile)
        }
    }
}

private struct ReminderRow: View {
    @Environment(ProfileStore.self) private var store
    let meal: Meal
    var allowed: Bool
    var onPermission: (ReminderScheduler.Permission) -> Void

    private var reminder: Reminder { store.profile.reminder(for: meal) }

    var body: some View {
        Section {
            Toggle(isOn: Binding(get: { reminder.enabled && allowed }, set: { on in
                guard on else { update { $0.enabled = false }; return }
                // Turn on only once notifications are allowed (#26).
                Task { @MainActor in
                    if await ReminderScheduler.requestPermission() {
                        onPermission(.allowed)
                        update { $0.enabled = true }
                    } else {
                        onPermission(.denied)
                        Haptics.warning()
                    }
                }
            })) {
                Label { Text(meal.name) } icon: { MealGlyph(meal: meal, size: 20) }
            }
            if reminder.enabled && allowed {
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

/// Shown at the bottom of Me (#115) and linked from About (#116). Text supplied by the owner; keep it verbatim.
enum HealthDisclaimer {
    static let title = "Important Notice & Disclaimer"
    static let paragraphs = [
        "Nouri is a free, independently developed software project created to demonstrate software engineering, design, and food visualization capabilities. It is provided for general informational, educational, and recreational purposes only.",
        "Nouri is not intended to be used as a medical device, clinical tool, or substitute for professional medical, nutritional, or dietary advice. It is not intended to diagnose, treat, monitor, cure, or prevent any medical condition.",
        "Nouri’s nutritional information, calorie estimates, dietary reference values, hydration estimates, portion calculations, and insights, as well as Pip’s responses, may be inaccurate, incomplete, outdated, or unsuitable for your individual circumstances.",
        "Do not rely on Nouri to make medical or personal dietary decisions. Consult a qualified healthcare professional, such as a doctor or registered dietitian, before making significant changes to your diet, nutrition, or hydration, particularly if you are pregnant or breastfeeding, have a medical condition or eating disorder, or take medication.",
        "Nouri is intended exclusively for adults aged 18 and older.",
        "Nouri is provided “AS IS” and “AS AVAILABLE,” without warranties of any kind, express or implied, to the maximum extent permitted by applicable law.",
        "To the maximum extent permitted by applicable law, Cyclebyte LLC, its developers, and contributors disclaim liability for damages, losses, injuries, or adverse outcomes arising from the use of or reliance upon Nouri or its content.",
        "Nothing in this notice excludes or limits liability or consumer rights that cannot lawfully be excluded or limited.",
        "In a medical emergency, contact your local emergency services."
    ]
    static var text: String { paragraphs.joined(separator: "\n\n") }
}
