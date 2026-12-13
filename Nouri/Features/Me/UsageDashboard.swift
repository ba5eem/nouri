import SwiftUI
import SwiftData
import UIKit

/// On-device usage log, like Portion Size's analytics dashboard: sessions, taps, searches,
/// errors, logging methods, most-logged meal and the daily logging trend.
/// Your own logging comes first, in Nouri's meal glyphs; app health sits below for bug reports (#129–#132).
struct UsageDashboard: View {
    @Environment(\.scenePhase) private var scenePhase
    @State private var summary: UsageSummary?
    @State private var days: [UsageSummary.Day] = []
    @State private var confirmClear = false
    @ScaledMetric(relativeTo: .body) private var glyph: CGFloat = 22

    var body: some View {
        List {
            Section {
                Text("A private record of how you use Nouri. It stays on this phone and is never sent anywhere.")
                    .font(Typo.callout)
                    .foregroundStyle(Palette.ink2)
            }
            if let summary {
                if summary.isEmpty {
                    emptyState
                } else {
                    content(summary)
                }
            }
        }
        .scrollContentBackground(.hidden)
        .contentMargins(.bottom, 96, for: .scrollContent)  // clear of the floating tab bar
        .background(Palette.canvas)
        .navigationTitle("Usage log")
        .confirmationDialog("Clear the usage log?", isPresented: $confirmClear, titleVisibility: .visible) {
            Button("Clear", role: .destructive) { UsageLog.shared.clear(); reload() }
        } message: {
            Text("Your meals stay. Only this log is cleared.")
        }
        .onAppear(perform: reload)
        .refreshable { @MainActor in reload() }
        .onChange(of: scenePhase) { _, phase in if phase == .active { reload() } }
    }

    /// Reads the log once and works everything out from it, instead of on every redraw (#132).
    private func reload() {
        let next = UsageSummary(UsageLog.shared.events())
        summary = next
        days = next.days()
    }

    // MARK: - Sections

    @ViewBuilder
    private func content(_ s: UsageSummary) -> some View {
        Section("Your meals") {
            Text(mealsSentence(s)).foregroundStyle(Palette.ink)
            ForEach(s.mealCounts, id: \.0) { meal, count in
                LabeledContent {
                    Text("\(count)").monospacedDigit()
                } label: {
                    Label { Text(meal.name) } icon: { MealGlyph(meal: meal, size: glyph) }
                }
            }
            if s.skipped > 0 {
                LabeledContent {
                    Text("\(s.skipped)").monospacedDigit()
                } label: {
                    Label("Marked “didn’t eat”", systemImage: "moon.zzz")
                }
            }
        }
        .font(Typo.body)

        Section {
            DaysLogged(days: days)
        } header: {
            Text("Days you logged")
        } footer: {
            Text("A day with a meal shows the glyph of the meal you logged most that day. Other days stay blank.")
        }

        Section("How you log") {
            if s.methods.isEmpty { Text("Nothing logged yet.").foregroundStyle(Palette.ink2) }
            ForEach(s.methods, id: \.0) { raw, count in
                LabeledContent {
                    Text("\(count)").monospacedDigit()
                } label: {
                    Label(UsageSummary.methodName(raw), systemImage: UsageSummary.methodIcon(raw))
                }
            }
        }
        .font(Typo.body)

        Section {
            stat("Searches typed", "\(s.searchesTyped)")
            stat("Foods picked from search", "\(s.foodsPicked)")
        } header: {
            Text("Searches")
        } footer: {
            Text("Counted only. The words you search for aren’t kept.")
        }

        Section {
            stat("Times opened", "\(s.sessions)")
            stat("Average visit", s.averageSession.map(UsageSummary.duration) ?? "–")
            stat("Meals edited", "\(s.edits)")
            stat("Meals deleted", "\(s.deletions)")
            stat("Exports", "\(s.exports)")
        } header: {
            Text("For bug reports")
        } footer: {
            Text("Average visit is worked out from the visits that ended, from opening Nouri to leaving it.")
        }

        Section {
            if s.taps.isEmpty { Text("None yet.").foregroundStyle(Palette.ink2) }
            ForEach(s.taps, id: \.0) { name, count in stat(name, "\(count)") }
        } header: {
            Text("Buttons tapped")
        } footer: {
            Text("Counts the Add, camera, water and Learn video buttons, not every tap.")
        }

        if !s.tabs.isEmpty {
            Section("Tabs opened") {
                ForEach(s.tabs, id: \.0) { name, count in stat(name, "\(count)") }
            }
        }

        Section("Problems") {
            if s.problems.isEmpty {
                Text("No problems recorded.").foregroundStyle(Palette.ink2)
            }
            ForEach(s.problems) { ProblemRow(problem: $0) }
        }

        Section {
            Button("Clear usage log", role: .destructive) { confirmClear = true }
        } footer: {
            Text("Kept only on this phone for \(UsageLog.retentionDays) days. Never sent anywhere.")
        }
    }

    private var emptyState: some View {
        Section {
            VStack(alignment: .leading, spacing: Spacing.s) {
                HStack(spacing: Spacing.xs) {
                    ForEach([Meal.breakfast, .lunch, .dinner]) { MealGlyph(meal: $0, size: glyph) }
                }
                Text("Nothing here yet").font(Typo.headline).foregroundStyle(Palette.ink)
                Text("As you log meals, this fills in with the meals that come up most, the ways you log them and the days you logged.")
                    .font(Typo.callout)
                    .foregroundStyle(Palette.ink2)
            }
            .padding(.vertical, Spacing.xs)
            .accessibilityElement(children: .combine)
        }
    }

    private func mealsSentence(_ s: UsageSummary) -> String {
        guard let top = s.mealCounts.first else { return "No meals logged yet." }
        let n = s.meals.count
        let meals = n == 1 ? "1 meal" : "\(n) meals"
        if s.mealCounts.count == 1 { return "\(meals) logged, all \(top.0.name.lowercased())." }
        return "\(meals) logged, most often \(top.0.name.lowercased())."
    }

    private func stat(_ title: String, _ value: String) -> some View {
        LabeledContent(title) { Text(value).monospacedDigit() }.font(Typo.body)
    }
}

/// The last two weeks as two rows of days. A day with a meal shows that meal's glyph; other days stay blank,
/// so nothing reads as a broken streak (#131).
private struct DaysLogged: View {
    let days: [UsageSummary.Day]
    @ScaledMetric(relativeTo: .body) private var size: CGFloat = 20

    var body: some View {
        let weeks = stride(from: 0, to: days.count, by: 7).map { Array(days[$0..<min($0 + 7, days.count)]) }
        let logged = days.filter { $0.meal != nil }
        VStack(alignment: .leading, spacing: Spacing.m) {
            Text(logged.isEmpty ? "No meals in the last \(days.count) days."
                                : "Logged on \(logged.count) of the last \(days.count) days.")
                .font(Typo.body)
                .foregroundStyle(Palette.ink)
            Grid(horizontalSpacing: Spacing.xs, verticalSpacing: Spacing.m) {
                ForEach(weeks.indices, id: \.self) { w in
                    GridRow {
                        ForEach(weeks[w]) { day in cell(day) }
                    }
                }
            }
        }
        .padding(.vertical, Spacing.xs)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Days you logged")
        .accessibilityValue(spoken(logged))
    }

    private func cell(_ day: UsageSummary.Day) -> some View {
        let isToday = Calendar.current.isDateInToday(day.day)
        let glyph = min(size, 36)
        return VStack(spacing: Spacing.xs) {
            Text(day.day.formatted(.dateTime.weekday(.narrow)))
                .font(Typo.caption)
                .foregroundStyle(Palette.ink2)
            ZStack {
                if let meal = day.meal { MealGlyph(meal: meal, size: glyph) }
            }
            .frame(width: glyph, height: glyph)
            Text(day.day.formatted(.dateTime.day()))
                .font(Typo.caption.weight(isToday ? .heavy : .medium))
                .foregroundStyle(isToday ? Palette.ink : Palette.ink2)
        }
        .frame(maxWidth: .infinity)
    }

    private func spoken(_ logged: [UsageSummary.Day]) -> String {
        guard let last = logged.last else { return "No meals in the last \(days.count) days." }
        let when = Calendar.current.isDateInToday(last.day) ? "today"
            : last.day.formatted(.dateTime.weekday(.wide).month(.wide).day())
        return "Logged on \(logged.count) of the last \(days.count) days, most recently \(when)."
    }
}

/// A recorded error in plain words, with the original text behind Details for bug reports (#130).
private struct ProblemRow: View {
    let problem: UsageSummary.Problem
    @State private var copied = false

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            Text(problem.headline).font(Typo.headline).foregroundStyle(Palette.ink)
            Text(problem.help).font(Typo.callout).foregroundStyle(Palette.ink2)
            Text(problem.date.formatted(date: .abbreviated, time: .shortened))
                .font(Typo.caption)
                .foregroundStyle(Palette.ink2)
            DisclosureGroup("Details") {
                VStack(alignment: .leading, spacing: Spacing.s) {
                    Text(problem.detail)
                        .font(.footnote.monospaced())
                        .foregroundStyle(Palette.ink2)
                        .textSelection(.enabled)
                    Button(copied ? "Copied" : "Copy details", systemImage: copied ? "checkmark" : "doc.on.doc") {
                        UIPasteboard.general.string = problem.detail
                        copied = true
                    }
                    .buttonStyle(.borderless)
                }
                .padding(.top, Spacing.xs)
            }
            .font(Typo.callout)
            .tint(Palette.accent)
        }
        .padding(.vertical, Spacing.xs)
    }
}
