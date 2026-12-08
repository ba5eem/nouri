import Foundation
import Observation

/// The bundled USDA food list, loaded once off the main thread.
@MainActor
@Observable
final class FoodDatabase {
    private(set) var isLoaded = false
    private(set) var loadError: String?
    private(set) var foods: [Food] = []
    private var index = SearchIndex(foods: [])
    private let scores = SearchScores.bundled()
    private var byID: [Int: Food] = [:]

    init() {}

    /// For previews and tests.
    init(foods: [Food]) {
        apply(foods)
    }

    private var loading = false

    func load() async {
        await load(from: Bundle.main.url(forResource: "foods", withExtension: "json"))
    }

    /// Loads a food list file; `nil` means it's missing. Separate from `load()` so tests can use broken files.
    func load(from url: URL?) async {
        guard !isLoaded, !loading else { return }
        loading = true
        loadError = nil
        defer { loading = false }
        do {
            let loaded = try await Task.detached(priority: .userInitiated) { () throws -> [Food] in
                guard let url else { throw CocoaError(.fileNoSuchFile) }
                let data = try Data(contentsOf: url)
                return try JSONDecoder().decode([Food].self, from: data)
            }.value
            guard !loaded.isEmpty else { throw CocoaError(.fileReadCorruptFile) }
            apply(loaded)
            loadError = nil
        } catch {
            loadError = "The food list couldn't be opened."
            UsageLog.shared.error("Food list failed to load: \(error.localizedDescription)")
        }
    }

    private func apply(_ list: [Food]) {
        foods = list
        index = SearchIndex(foods: list, scores: scores)
        byID = Dictionary(list.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        isLoaded = true
    }

    func search(_ query: String, limit: Int = 20) -> [Food] {
        index.search(query, limit: limit)
    }

    /// The index as a value, to rank results off the main thread (#34).
    var searchIndex: SearchIndex { index }

    func food(id: Int) -> Food? { byID[id] }
}
