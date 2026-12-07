import Foundation

/// Fast on-device food search over names and synonyms, ranked by match quality and the data's priority.
struct SearchIndex: Sendable {
    private struct Entry: Sendable {
        let food: Food
        let name: String
        let words: [String]
        let synonyms: [String]
    }

    private let entries: [Entry]

    init(foods: [Food]) {
        entries = foods.map { food in
            let name = SearchIndex.normalize(food.name)
            return Entry(
                food: food,
                name: name,
                words: name.split(separator: " ").map(String.init),
                synonyms: food.synonyms.map(SearchIndex.normalize)
            )
        }
    }

    static func normalize(_ text: String) -> String {
        let folded = text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
        let mapped = folded.unicodeScalars.map { CharacterSet.alphanumerics.contains($0) ? Character($0) : " " }
        return String(mapped).split(separator: " ").joined(separator: " ")
    }

    func search(_ raw: String, limit: Int = 40) -> [Food] {
        let query = SearchIndex.normalize(raw)
        guard !query.isEmpty else { return [] }
        let tokens = query.split(separator: " ").map(String.init)

        var scored: [(score: Double, index: Int)] = []
        for (index, entry) in entries.enumerated() {
            var score = 0.0
            if entry.name == query {
                score += 100
            } else if entry.synonyms.contains(query) {
                score += 80
            } else if entry.name.hasPrefix(query) {
                score += 60
            } else if entry.synonyms.contains(where: { $0.hasPrefix(query) }) {
                score += 45
            }

            let allTokensMatch = tokens.allSatisfy { token in
                entry.words.contains { $0.hasPrefix(token) } || entry.synonyms.contains { $0.contains(token) }
            }
            if allTokensMatch {
                score += 30
            } else if score == 0 {
                guard entry.name.contains(query) else { continue }
                score += 12
            }

            score += Double(entry.food.priority) * 4
            score -= Double(entry.name.count) * 0.08
            scored.append((score, index))
        }

        if scored.isEmpty {
            scored = fuzzy(tokens)
        }

        return scored
            .sorted { $0.score > $1.score }
            .prefix(limit)
            .map { entries[$0.index].food }
    }

    /// Typo tolerance: every query word within one edit of a word in the name.
    private func fuzzy(_ tokens: [String]) -> [(score: Double, index: Int)] {
        let usable = tokens.filter { $0.count >= 4 }
        guard !usable.isEmpty else { return [] }
        var result: [(score: Double, index: Int)] = []
        for (index, entry) in entries.enumerated() {
            let ok = usable.allSatisfy { token in
                entry.words.contains { word in
                    abs(word.count - token.count) <= 1 && SearchIndex.distance(word, token) <= 1
                }
            }
            if ok {
                result.append((Double(entry.food.priority) * 4 - Double(entry.name.count) * 0.08, index))
            }
        }
        return result
    }

    static func distance(_ a: String, _ b: String) -> Int {
        let a = Array(a), b = Array(b)
        if a.isEmpty { return b.count }
        if b.isEmpty { return a.count }
        var previous = Array(0...b.count)
        for i in 1...a.count {
            var current = [i] + Array(repeating: 0, count: b.count)
            for j in 1...b.count {
                current[j] = min(previous[j] + 1, current[j - 1] + 1,
                                 previous[j - 1] + (a[i - 1] == b[j - 1] ? 0 : 1))
            }
            previous = current
        }
        return previous[b.count]
    }

    /// Splits "eggs, toast and coffee" into separate searches.
    static func phrases(in raw: String) -> [String] {
        raw.replacingOccurrences(of: " and ", with: ",")
            .replacingOccurrences(of: " with ", with: ",")
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
    }
}
