import SwiftUI
import SwiftData
import Charts

/// On-device usage log, like Portion Size's analytics dashboard: sessions, taps, searches,
/// errors, logging methods, most-logged meal and the daily logging trend.
struct UsageDashboard: View {
    @State private var events: [UsageEvent] = []
    @State private var confirmClear = false

    private func events(_ e: UsageLog.Event) -> [UsageEvent] { events.filter { $0.name == e.rawValue } }

    private var averageSession: String {
        let lengths = events(.sessionEnd).compactMap { Double($0.detail) }
        guard !lengths.isEmpty else { return "–" }
        let avg = lengths.reduce(0, +) / Double(lengths.count)
        return avg < 60 ? "\(Int(avg)) s" : "\(Int(avg / 60)) min"
    }

    private var methods: [(String, Int)] {
        let names = events(.mealLogged).map { String($0.detail.split(separator: "|").first ?? "") }
        return Dictionary(grouping: names, by: { $0 }).map { ($0.key, $0.value.count) }.sorted { $0.1 > $1.1 }
    }

    private var mostLoggedMeal: String {
        let meals = events(.mealLogged).compactMap { $0.detail.split(separator: "|").last.map(String.init) }
        guard let top = Dictionary(grouping: meals, by: { $0 }).max(by: { $0.value.count < $1.value.count }) else { return "–" }
        return Meal(rawValue: top.key)?.name ?? top.key
    }

    private struct DayCount: Identifiable { let day: Date; let count: Int; var id: Date { day } }

    private var trend: [DayCount] {
        let cal = Calendar.current
        let today = cal.startOfDay(for: .now)
        let logged = events(.mealLogged)
        return (0..<14).reversed().compactMap { offset in
            guard let d = cal.date(byAdding: .day, value: -offset, to: today) else { return nil }
            return DayCount(day: d, count: logged.filter { cal.startOfDay(for: $0.date) == d }.count)
        }
    }

    private func top(_ list: [UsageEvent], _ n: Int = 5) -> [(String, Int)] {
        Dictionary(grouping: list.map(\.detail), by: { $0 }).map { ($0.key, $0.value.count) }
            .sorted { $0.1 > $1.1 }.prefix(n).map { $0 }
    }

    var body: some View {
        List {
            Section("Overview") {
                stat("Sessions", "\(events(.sessionStart).count)")
                stat("Average session", averageSession)
                stat("Taps", "\(events(.tap).count)")
                stat("Food searches", "\(events(.search).count)")
                stat("Errors", "\(events(.error).count)")
                stat("Meals logged", "\(events(.mealLogged).count)")
                stat("Most-logged meal", mostLoggedMeal)
            }
            Section("Daily logging, last 14 days") {
                Chart(trend) { d in
                    BarMark(x: .value("Day", d.day, unit: .day), y: .value("Meals", d.count))
                        .foregroundStyle(FoodGroup.grains.swatch.slab)
                        .cornerRadius(4)
                }
                .frame(height: 150)
                .accessibilityLabel("Meals logged per day chart")
            }
            Section("Logging methods") {
                if methods.isEmpty { Text("Nothing logged yet.").foregroundStyle(Palette.ink2) }
                ForEach(methods, id: \.0) { name, count in stat(methodName(name), "\(count)") }
            }
            Section {
                let searches = events(.search)
                stat("Searches typed", "\(searches.filter { $0.detail != "picked" }.count)")
                stat("Foods picked from search", "\(searches.filter { $0.detail == "picked" }.count)")
            } header: {
                Text("Searches")
            } footer: {
                Text("Counted only. The words you search for aren’t kept.")
            }
            Section("Most-tapped") {
                let list = top(events(.tap))
                if list.isEmpty { Text("No taps recorded yet.").foregroundStyle(Palette.ink2) }
                ForEach(list, id: \.0) { name, count in stat(name, "\(count)") }
            }
            Section("Recent errors") {
                let errors = Array(events(.error).prefix(10))
                if errors.isEmpty { Text("No errors.").foregroundStyle(Palette.ink2) }
                ForEach(errors) { e in
                    VStack(alignment: .leading) {
                        Text(e.detail).font(Typo.callout)
                        Text(e.date.formatted(date: .abbreviated, time: .shortened)).font(Typo.caption).foregroundStyle(Palette.ink2)
                    }
                }
            }
            Section {
                Button("Clear usage log", role: .destructive) { confirmClear = true }
            } footer: {
                Text("Kept only on this phone for \(UsageLog.retentionDays) days. Never sent anywhere.")
            }
        }
        .scrollContentBackground(.hidden)
        .contentMargins(.bottom, 96, for: .scrollContent)  // clear of the floating tab bar
        .background(Palette.canvas)
        .navigationTitle("Usage log")
        .confirmationDialog("Clear the usage log?", isPresented: $confirmClear, titleVisibility: .visible) {
            Button("Clear", role: .destructive) { UsageLog.shared.clear(); events = [] }
        }
        .onAppear { events = UsageLog.shared.events() }
    }

    private func stat(_ title: String, _ value: String) -> some View {
        LabeledContent(title, value: value).font(Typo.body)
    }

    private func methodName(_ raw: String) -> String {
        switch raw {
        case "search": return "Search"
        case "photoTag": return "Photo and tag"
        case "photoOnly": return "Photo only"
        case "memory": return "From memory"
        case "recent": return "Recent meal"
        case "usual": return "Usual"
        case "skipped": return "Didn’t eat"
        default: return raw.isEmpty ? "Other" : raw
        }
    }
}
