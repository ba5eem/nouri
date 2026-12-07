import SwiftUI
import SwiftData

struct RootView: View {
    @Environment(\.modelContext) private var context
    @Environment(ProfileStore.self) private var profileStore

    @State private var tab: NouriTab = .today
    @State private var currentMeal = Meal.suggested(for: .now)
    @State private var logRequest: LogRequest?
    @State private var editing: MealEntry?
    @State private var celebration: Celebration?

    struct LogRequest: Identifiable {
        let id = UUID()
        var meal: Meal
        var day: Date
        var camera: Bool
    }

    struct Celebration: Identifiable {
        let id = UUID()
        var meal: Meal
        var foods: [LoggedFood]
    }

    var body: some View {
        ZStack {
            Group {
                switch tab {
                case .today:
                    TodayView(currentMeal: $currentMeal,
                              onAdd: { logRequest = LogRequest(meal: $0, day: .now, camera: false) },
                              onCamera: { logRequest = LogRequest(meal: $0, day: .now, camera: true) },
                              onEdit: { editing = $0 },
                              onRepeated: { foods, meal in celebrate(foods, meal) })
                case .diary:
                    DiaryView(onAdd: { meal, day in logRequest = LogRequest(meal: meal, day: day, camera: false) },
                              onEdit: { editing = $0 })
                case .insights:
                    InsightsView()
                case .me:
                    MeView()
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                NouriTabBar(selection: $tab)
                    .padding(.bottom, 4)
            }

            if let celebration {
                CelebrationView(meal: celebration.meal, foods: celebration.foods,
                                pipEnabled: profileStore.profile.pipEnabled,
                                onUndo: {
                                    MealLog.remove(celebration.foods, context: context)
                                    withAnimation(Motion.gentle) { self.celebration = nil }
                                },
                                onDone: {
                                    guard self.celebration?.id == celebration.id else { return }
                                    withAnimation(Motion.gentle) { self.celebration = nil }
                                })
                .id(celebration.id)
                .transition(.opacity)
                .zIndex(10)
            }
        }
        .sheet(item: $logRequest) { request in
            LogSheet(meal: request.meal, day: request.day, startWithCamera: request.camera) { foods, meal in
                if Calendar.current.isDateInToday(request.day) { currentMeal = meal }
                celebrate(foods, meal)
            }
        }
        .sheet(item: $editing) { entry in
            EditMealSheet(entry: entry) { meal, day in
                Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(400))
                    logRequest = LogRequest(meal: meal, day: day, camera: false)
                }
            }
        }
    }

    private func celebrate(_ foods: [LoggedFood], _ meal: Meal) {
        guard !foods.isEmpty else { return }
        withAnimation(Motion.gentle) { celebration = Celebration(meal: meal, foods: foods) }
    }
}

#Preview {
    RootView()
        .environment(FoodDatabase(foods: []))
        .environment(ProfileStore())
        .modelContainer(for: [MealEntry.self, LoggedFood.self], inMemory: true)
}
