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
    @State private var showTutorial = false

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

    private var tabs: [NouriTab] {
        guard FeatureFlags.screenToggles else { return NouriTab.allCases }
        return NouriTab.allCases.filter { $0 != .insights || profileStore.profile.showInsights }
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
                              onRepeated: { foods, meal in celebrate(foods, meal) },
                              onOpenProfile: { tab = .me })
                case .diary:
                    DiaryView(onAdd: { meal, day in logRequest = LogRequest(meal: meal, day: day, camera: false) },
                              onEdit: { editing = $0 })
                case .insights:
                    InsightsView(onOpenProfile: { tab = .me })
                case .me:
                    MeView()
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                NouriTabBar(selection: $tab, tabs: tabs)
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
                    try? await Task.sleep(for: .milliseconds(450))
                    logRequest = LogRequest(meal: meal, day: day, camera: false)
                }
            }
        }
        .fullScreenCover(isPresented: $showTutorial) { TutorialView() }
        .onAppear {
            if !profileStore.hasSeenTutorial { showTutorial = true }
        }
        .onChange(of: profileStore.profile.showInsights) { _, show in
            if FeatureFlags.screenToggles && !show && tab == .insights { tab = .today }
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
        .modelContainer(for: [MealEntry.self, LoggedFood.self, UsageEvent.self], inMemory: true)
}
