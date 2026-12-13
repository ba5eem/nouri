import SwiftUI
import SwiftData
import UniformTypeIdentifiers

/// Pick a Nouri export, see what's in it, then add it to this phone or replace what's here (#70).
struct RestoreButton: View {
    @State private var picking = false
    @State private var file: IdentifiedFile?
    @State private var problem: String?
    @State private var reading = false

    var body: some View {
        Button { picking = true } label: {
            HStack {
                Label("Restore from a backup…", systemImage: "arrow.down.doc")
                if reading { Spacer(); ProgressView() }
            }
        }
        .disabled(reading)
        .fileImporter(isPresented: $picking, allowedContentTypes: [.json]) { result in
            guard case .success(let url) = result else { return }
            read(url)
        }
        .sheet(item: $file) { wrapped in
            RestoreSheet(file: wrapped.file)
        }
        .alert("Couldn’t open that file", isPresented: Binding(get: { problem != nil }, set: { if !$0 { problem = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(problem ?? "")
        }
    }

    private struct IdentifiedFile: Identifiable {
        let id = UUID()
        let file: DataImport.Plan
    }

    private func read(_ url: URL) {
        reading = true
        Task {
            let outcome = await Task.detached(priority: .userInitiated) { () -> Swift.Result<DataImport.Plan, Error> in
                let scoped = url.startAccessingSecurityScopedResource()
                defer { if scoped { url.stopAccessingSecurityScopedResource() } }
                do {
                    // Checked before reading, so a huge file is never loaded into memory (#146).
                    if let size = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize, size > DataImport.Limits.fileBytes {
                        throw DataImport.ImportError.tooLarge
                    }
                    return .success(try DataImport.parse(Data(contentsOf: url, options: .mappedIfSafe)))
                } catch { return .failure(error) }
            }.value
            reading = false
            switch outcome {
            case .success(let parsed): file = IdentifiedFile(file: parsed)
            case .failure(let error):
                problem = (error as? DataImport.ImportError)?.errorDescription
                    ?? "It may not be a Nouri export, or it’s damaged. Try exporting again from the other phone."
            }
        }
    }
}

struct RestoreSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Environment(ProfileStore.self) private var profileStore
    let file: DataImport.Plan

    @State private var replace = false
    @State private var restoreProfile = false
    @State private var confirmReplace = false
    @State private var result: DataImport.Result?

    private var summary: DataImport.Summary { DataImport.summary(of: file) }
    /// What restoring would do right now: the same comparison the restore itself uses (#79).
    /// Worked out when the sheet opens and when Replace changes, not on every redraw (#150).
    @State private var planned = DataImport.Result()
    private var canRestore: Bool { replace ? file.canReplace : file.hasRecords }

    var body: some View {
        NavigationStack {
            Form {
                if let result {
                    doneSection(result)
                } else {
                    contentsSection
                    if file.hasRecords {
                        optionsSection
                        plannedSection
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(Palette.canvas)
            .navigationTitle("Restore")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if result == nil {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Restore") { if replace { confirmReplace = true } else { run() } }
                            .bold()
                            .disabled(!canRestore)
                    }
                } else {
                    ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() }.bold() }
                }
            }
            .confirmationDialog("Replace the meals and water on this phone?", isPresented: $confirmReplace, titleVisibility: .visible) {
                Button("Replace", role: .destructive) { run() }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text(replaceWarning)
            }
            .saveProblemAlert(inSheet: true)
            .onAppear { restoreProfile = summary.hasProfile && !profileStore.profile.isComplete }
            .task(id: replace) { planned = DataImport.preview(file, replace: replace, context: context) }
        }
        .interactiveDismissDisabled(result == nil)
    }

    private var contentsSection: some View {
        let s = summary
        return Section {
            LabeledContent("Meals", value: "\(s.meals)")
            if let first = s.firstDate, let last = s.lastDate {
                LabeledContent("Dates", value: first == last ? pretty(first) : "\(pretty(first)) – \(pretty(last))")
            }
            if s.photos > 0 { LabeledContent("Photos", value: "\(s.photos)") }
            if s.water > 0 { LabeledContent("Water splashes", value: "\(s.water)") }
            if s.favorites > 0 { LabeledContent("Favorites", value: "\(s.favorites)") }
            if s.myFoods > 0 { LabeledContent("My foods", value: "\(s.myFoods)") }
            if let at = s.exportedAt { LabeledContent("Exported", value: at.formatted(date: .abbreviated, time: .shortened)) }
            if s.invalid > 0 {
                Label("\(s.invalid) \(s.invalid == 1 ? "record" : "records") couldn’t be read and will be left out",
                      systemImage: "exclamationmark.triangle")
                    .foregroundStyle(Palette.ink2)
            }
        } header: {
            Text("In this backup")
        } footer: {
            if !file.hasRecords {
                Text(s.invalid > 0 ? "Nothing in this backup could be read, so nothing here will change."
                                   : "This backup is empty, so there’s nothing to restore.")
            } else if s.usedPhoneTimeZone {
                Text("This is an older backup without calendar dates. Days were worked out in this phone’s time zone, so a meal saved while travelling may land on a neighboring day.")
            }
        }
    }

    private var plannedSection: some View {
        let p = planned
        return Section {
            LabeledContent("New meals", value: "\(p.mealsAdded)")
            LabeledContent("Foods to add", value: "\(p.foodsAdded)")
            if p.waterAdded > 0 { LabeledContent("Water splashes", value: "\(p.waterAdded)") }
            if p.favoritesAdded > 0 { LabeledContent("Favorites", value: "\(p.favoritesAdded)") }
            if p.myFoodsAdded > 0 { LabeledContent("My foods", value: "\(p.myFoodsAdded)") }
            if p.skipped > 0 { LabeledContent("Already here, skipped", value: "\(p.skipped)") }
        } header: {
            Text("What restoring does")
        } footer: {
            notes(p)
        }
    }

    @ViewBuilder private func notes(_ r: DataImport.Result) -> some View {
        let lines = [
            r.keptBoth > 0 ? "\(r.keptBoth) favorite or food with the same name but different contents is kept as well, marked “from backup”." : nil,
            r.pinsAdded > 0 ? "\(r.pinsAdded) photo \(r.pinsAdded == 1 ? "pin goes" : "pins go") back on foods already here, because their photo comes back too." : nil,
            r.pinsLeftOff > 0 ? "\(r.pinsLeftOff) photo \(r.pinsLeftOff == 1 ? "pin is" : "pins are") left off: the meal here keeps its own photo, and those pins belong to a different one." : nil,
            replace && !file.canReplace ? "There are no meals or water in this backup to replace with, so replacing isn’t available." : nil
        ].compactMap { $0 }
        if !lines.isEmpty { Text(lines.joined(separator: " ")) }
    }

    private var replaceWarning: String {
        var text = "Meals and water already here are removed first. Favorites and My foods are kept and merged."
        if file.invalid > 0 {
            text += " \(file.invalid) unreadable \(file.invalid == 1 ? "record" : "records") in the backup will be left out."
        }
        return text
    }

    private var optionsSection: some View {
        Section {
            Toggle("Replace meals and water on this phone", isOn: $replace)
            if summary.hasProfile {
                Toggle("Also restore profile and settings", isOn: $restoreProfile)
            }
        } footer: {
            Text(replace ? "The backup’s meals and water replace the ones here. Your profile changes only if you turn that on, and only after the meals are saved."
                         : "Adds the backup to what’s here. Anything already on this phone is recognized and skipped, so restoring twice is safe. The settings password is never in a backup.")
        }
    }

    private func doneSection(_ r: DataImport.Result) -> some View {
        Section {
            VStack(alignment: .leading, spacing: Spacing.s) {
                PipView(mood: .delighted, size: 56)
                Text(r.invalid > 0 ? "Restored what could be read" : "All restored").font(Typo.title2).foregroundStyle(Palette.ink)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            LabeledContent("New meals", value: "\(r.mealsAdded)")
            LabeledContent("Foods added", value: "\(r.foodsAdded)")
            if r.skipped > 0 { LabeledContent("Already here, skipped", value: "\(r.skipped)") }
            if r.invalid > 0 { LabeledContent("Couldn’t be read, left out", value: "\(r.invalid)") }
            if r.waterAdded > 0 { LabeledContent("Water splashes", value: "\(r.waterAdded)") }
            if r.favoritesAdded > 0 { LabeledContent("Favorites", value: "\(r.favoritesAdded)") }
            if r.myFoodsAdded > 0 { LabeledContent("My foods", value: "\(r.myFoodsAdded)") }
            if r.profileRestored { Label("Profile and settings restored", systemImage: "checkmark.circle") }
        } footer: {
            notes(r)
        }
    }

    private func pretty(_ date: String) -> String {
        guard let key = DataImport.key(for: date), let day = CivilDay.start(of: key) else { return date }
        return day.formatted(date: .abbreviated, time: .omitted)
    }

    private func run() {
        guard let r = DataImport.apply(file, replace: replace, restoreProfile: restoreProfile, context: context,
                                       profileStore: profileStore) else { return }
        Haptics.success()
        withAnimation(Motion.gentle) { result = r }
    }
}
