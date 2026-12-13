import SwiftUI
import SwiftData

enum PipMood {
    /// One mood for the whole app, from what's on today's plate.
    static func today(_ entries: [MealEntry], now: Date = .now) -> PipView.Mood {
        let today = Calendar.current.startOfDay(for: now)
        let foods = entries.filter { $0.day == today }.flatMap(\.foods)
        // Before the first meal Pip waits, awake; Pip only sleeps at night (#137).
        if foods.isEmpty {
            let hour = Calendar.current.component(.hour, from: now)
            return (5..<22).contains(hour) ? .calm : .asleep
        }
        let groups = Set(foods.flatMap { $0.nutrients.plateAmounts().map(\.0) })
        return groups.count >= 4 ? .delighted : .content
    }
}

/// Pip, travelling with you: the same mood on every screen. Hidden when Pip is turned off.
struct PipCompanion: View {
    @Environment(ProfileStore.self) private var store
    @Query private var entries: [MealEntry]
    var size: CGFloat = 44
    var cheer: Int = 0

    var body: some View {
        if store.profile.pipEnabled {
            PipView(mood: PipMood.today(entries), size: size, cheer: cheer, askable: true)
        }
    }
}
