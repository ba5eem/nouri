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
        let file: DataImport.File
    }

    private func read(_ url: URL) {
        reading = true
        Task {
            let outcome = await Task.detached(priority: .userInitiated) { () -> Swift.Result<DataImport.File, Error> in
                let scoped = url.startAccessingSecurityScopedResource()
                defer { if scoped { url.stopAccessingSecurityScopedResource() } }
                do { return .success(try DataImport.parse(Data(contentsOf: url))) } catch { return .failure(error) }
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
    let file: DataImport.File

    @State private var replace = false
    @State private var restoreProfile = false
    @State private var confirmReplace = false
    @State private var result: DataImport.Result?

    private var summary: DataImport.Summary { DataImport.summary(of: file) }

    var body: some View {
        NavigationStack {
            Form {
                if let result {
                    doneSection(result)
                } else {
                    contentsSection
                    optionsSection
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
                        Button("Restore") { if replace { confirmReplace = true } else { run() } }.bold()
                    }
                } else {
                    ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() }.bold() }
                }
            }
            .confirmationDialog("Replace the meals and water on this phone?", isPresented: $confirmReplace, titleVisibility: .visible) {
                Button("Replace", role: .destructive) { run() }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Meals and water already here are removed first. Favorites and My foods are kept and merged.")
            }
            .saveProblemAlert(inSheet: true)
            .onAppear { restoreProfile = summary.hasProfile && !profileStore.profile.isComplete }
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
        } header: {
            Text("In this backup")
        }
    }

    private var optionsSection: some View {
        Section {
            Toggle("Replace meals and water on this phone", isOn: $replace)
            if summary.hasProfile {
                Toggle("Also restore profile and settings", isOn: $restoreProfile)
            }
        } footer: {
            Text(replace ? "Everything in the backup replaces the meals and water here."
                         : "Adds the backup to what’s here. Anything already on this phone is recognized and skipped, so restoring twice is safe. The settings password is never in a backup.")
        }
    }

    private func doneSection(_ r: DataImport.Result) -> some View {
        Section {
            VStack(alignment: .leading, spacing: Spacing.s) {
                PipView(mood: .delighted, size: 56)
                Text("All restored").font(Typo.title2).foregroundStyle(Palette.ink)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            LabeledContent("New meals", value: "\(r.mealsAdded)")
            LabeledContent("Foods added", value: "\(r.foodsAdded)")
            if r.skipped > 0 { LabeledContent("Already here, skipped", value: "\(r.skipped)") }
            if r.waterAdded > 0 { LabeledContent("Water splashes", value: "\(r.waterAdded)") }
            if r.favoritesAdded > 0 { LabeledContent("Favorites", value: "\(r.favoritesAdded)") }
            if r.myFoodsAdded > 0 { LabeledContent("My foods", value: "\(r.myFoodsAdded)") }
            if r.profileRestored { Label("Profile and settings restored", systemImage: "checkmark.circle") }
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
