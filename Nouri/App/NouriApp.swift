import SwiftUI
import SwiftData

@main
struct NouriApp: App {
    @State private var database = FoodDatabase()
    @State private var profileStore = ProfileStore()
    @Environment(\.scenePhase) private var scenePhase
    private let container: ModelContainer

    init() {
        Fonts.register()
        do {
            container = try ModelContainer(for: MealEntry.self, LoggedFood.self, UsageEvent.self)
        } catch {
            fatalError("Couldn't open Nouri's data store: \(error)")
        }
        UsageLog.shared.configure(container.mainContext)
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(database)
                .environment(profileStore)
                .task {
                    await database.load()
                    if profileStore.profile.autoRemoveOldPhotos {
                        PhotoCleanup.run(retentionDays: 28, context: container.mainContext)
                    }
                }
                .onChange(of: database.isLoaded) { _, loaded in
                    if loaded {
                        SaturatedFatFix.runOnce(database: database, context: container.mainContext)
                    }
                }
                .tint(Palette.ink)  // system controls in Nouri's ink, not green (issue #12)
                .preferredColorScheme(profileStore.profile.appearance.colorScheme)
        }
        .modelContainer(container)
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .active: UsageLog.shared.startSession()
            case .background: UsageLog.shared.endSession()
            default: break
            }
        }
    }
}

extension Appearance {
    var colorScheme: ColorScheme? {
        switch self {
        case .light: return .light
        case .dark: return .dark
        case .system: return nil
        }
    }
}
