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
    @State private var askingPip = false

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
        var undo: MealLog.UndoRecord
    }

    private var tabs: [NouriTab] {
        guard FeatureFlags.screenToggles else { return NouriTab.allCases }
        return NouriTab.allCases.filter { $0 != .insights || profileStore.profile.showInsights }
    }

    @State private var keyboard = KeyboardObserver.shared

    var body: some View {
        ZStack {
            Group {
                switch tab {
                case .today:
                    TodayView(currentMeal: $currentMeal,
                              onAdd: { logRequest = LogRequest(meal: $0, day: .now, camera: false) },
                              onCamera: { logRequest = LogRequest(meal: $0, day: .now, camera: true) },
                              onEdit: { editing = $0 },
                              onRepeated: { logged, meal in celebrate(logged, meal) },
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
                // While typing, the tab bar steps aside instead of riding up on the keyboard (#114).
                if !keyboard.isVisible {
                    NouriTabBar(selection: $tab, tabs: tabs)
                        .padding(.bottom, 4)
                }
            }

            if let celebration {
                CelebrationView(meal: celebration.meal, foods: celebration.foods,
                                pipEnabled: profileStore.profile.pipEnabled,
                                onUndo: {
                                    // Only the banner on screen can undo, and only its own write (#89).
                                    guard self.celebration?.id == celebration.id,
                                          MealLog.undo(celebration.undo, context: context) else { return }
                                    withAnimation(Motion.gentle) { self.celebration = nil }
                                },
                                onDone: {
                                    guard self.celebration?.id == celebration.id else { return }
                                    withAnimation(Motion.gentle) { self.celebration = nil }
                                })
                .id(celebration.id)
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .zIndex(10)
            }
        }
        // Only the main screens: sheets on top don't open a second sheet.
        .environment(\.askPip, profileStore.profile.pipEnabled ? AskPipAction { askingPip = true } : nil)
        .sheet(item: $logRequest) { request in
            LogSheet(meal: request.meal, day: request.day, startWithCamera: request.camera) { logged, meal in
                if Calendar.current.isDateInToday(request.day) { currentMeal = meal }
                celebrate(logged, meal)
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
        .sheet(isPresented: $askingPip) {
            AskPipSheet().presentationDetents([.large])  // every question in view (#107)
        }
        .saveProblemAlert()
        .onAppear {
            if !profileStore.hasSeenTutorial { showTutorial = true }
        }
        .onChange(of: profileStore.profile.showInsights) { _, show in
            if FeatureFlags.screenToggles && !show && tab == .insights { tab = .today }
        }
    }

    private func celebrate(_ logged: MealLog.Logged, _ meal: Meal) {
        guard !logged.foods.isEmpty else { return }
        withAnimation(Motion.gentle) { celebration = Celebration(meal: meal, foods: logged.foods, undo: logged.undo) }
    }
}

#Preview {
    RootView()
        .environment(FoodDatabase(foods: []))
        .environment(ProfileStore())
        .modelContainer(for: [MealEntry.self, LoggedFood.self, UsageEvent.self], inMemory: true)
}
