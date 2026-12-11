import SwiftUI
import SwiftData

/// "This week": one or two gentle observations from the days you logged, each opening the meals behind it (#73).
struct WeeklyNotesCard: View {
    @Environment(ProfileStore.self) private var profileStore
    @Query private var entries: [MealEntry]
    @Query private var water: [WaterSip]

    private var notes: [Observation] {
        let waterDays = profileStore.profile.showWater ? Set(water.map(\.dayKey)) : []
        return WeeklyObservations.make(entries: entries, waterDays: waterDays)
    }

    var body: some View {
        let list = notes
        if !list.isEmpty {
            VStack(alignment: .leading, spacing: Spacing.s) {
                Text("This week").font(Typo.title2).foregroundStyle(Palette.ink)
                ForEach(list) { note in
                    if note.entryIDs.isEmpty {
                        row(note, link: false)
                    } else {
                        NavigationLink {
                            ObservationMealsView(note: note, entries: entries.filter { note.entryIDs.contains($0.id) })
                        } label: { row(note, link: true) }
                        .buttonStyle(PressDownStyle())
                        .accessibilityHint("Shows the meals behind this")
                    }
                }
                Text("From the days you logged in the last 7 days.")
                    .font(Typo.caption).foregroundStyle(Palette.ink2)
            }
        }
    }

    private func row(_ note: Observation, link: Bool) -> some View {
        HStack(spacing: Spacing.m) {
            icon(note.icon).frame(width: 30, height: 30)
            Text(note.text).font(Typo.headline).foregroundStyle(Palette.ink)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
            if link { Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(Palette.ink2) }
        }
        .padding(Spacing.m)
        .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Palette.surface))
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private func icon(_ icon: Observation.Icon) -> some View {
        switch icon {
        case .group(let group): GroupShapeView(group: group, seed: 5, slab: false)
        case .meal(let meal): MealGlyph(meal: meal, size: 26)
        case .water: SoftShape(kind: .drop).fill(Color(hex: 0x6CB8E6)).padding(4)
        case .food: Image(systemName: "heart.fill").font(.title3).foregroundStyle(Palette.blush)
        }
    }
}

/// The meals behind one observation, newest first.
struct ObservationMealsView: View {
    let note: Observation
    let entries: [MealEntry]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.s) {
                Text(note.text).font(Typo.callout).foregroundStyle(Palette.ink2)
                    .padding(.bottom, Spacing.s)
                ForEach(entries.sorted { ($0.dayKey, $0.meal.order) > ($1.dayKey, $1.meal.order) }) { entry in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(entry.day.formatted(.dateTime.weekday(.wide).month().day()))
                            .font(Typo.caption).foregroundStyle(Palette.ink2)
                        MealRow(entry: entry)
                    }
                }
            }
            .padding(Spacing.screen)
            .padding(.bottom, 100)
        }
        .background(Palette.canvas)
        .navigationTitle("This week")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
    }
}
