import SwiftUI
import SwiftData

@main
struct NouriApp: App {
    @State private var database = FoodDatabase()
    @State private var profileStore = ProfileStore()

    init() {
        Fonts.register()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(database)
                .environment(profileStore)
                .task { await database.load() }
                .tint(Palette.accent)
        }
        .modelContainer(for: [MealEntry.self, LoggedFood.self])
    }
}
