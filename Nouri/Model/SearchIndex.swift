import Foundation

/// Weights from Portion Size's config/search-scores.json (bundled as Resources/Data/search-scores.json).
struct SearchScores: Decodable, Sendable {
    struct Base: Decodable, Sendable {
        var exactSynonym = 1000.0, exactSimplifiedName = 970.0, exactName = 950.0
        var nameStartsWith = 700.0, simplifiedNameStartsWith = 680.0, synonymStartsWith = 600.0
        var nameIncludes = 300.0, simplifiedNameIncludes = 280.0, synonymIncludes = 200.0
    }
    struct CategoryBoost: Decodable, Sendable { var preferredExactSynonym = 250.0, preferredOther = 150.0 }
    struct CategoryPenalty: Decodable, Sendable { var ultraDiscouraged = -750.0, otherDiscouraged = -300.0 }
    struct Common: Decodable, Sendable {
        var categoryBoost = CategoryBoost()
        var categoryPenalty = CategoryPenalty()
        var derivativeKeywordPenalty = -350.0
        var problematicNamePhrasePenalty = -200.0
        var meatlessItemPenalty = -500.0
    }
    struct General: Decodable, Sendable { var beveragePenalty = -400.0 }

    var baseScores = Base()
    var commonFoodQueryAdjustments = Common()
    var generalAdjustments = General()

    static let standard = SearchScores()

    static func bundled() -> SearchScores {
        guard let url = Bundle.main.url(forResource: "search-scores", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let scores = try? JSONDecoder().decode(SearchScores.self, from: data) else { return .standard }
        return scores
    }
}

/// On-device food search. A port of Portion Size's tuned ranking, plus typo tolerance.
struct SearchIndex: Sendable {
    private struct Entry: Sendable {
        let food: Food
        let name: String
        let simplified: String
        let synonyms: [String]
        let category: String
        let words: [String]
        let nameWords: [String]
        let leadWords: [String]
        let initials: Set<Character>
    }

    private let entries: [Entry]
    private let scores: SearchScores

    init(foods: [Food], scores: SearchScores = .standard) {
        self.scores = scores
        entries = foods.map { food in
            let name = SearchIndex.normalize(food.name)
            let simplified = SearchIndex.normalize(food.simplifiedName)
            let synonyms = food.synonyms.map(SearchIndex.normalize).filter { !$0.isEmpty }
            var initials = Set<Character>()
            for text in [name, simplified] + synonyms { if let c = text.first { initials.insert(c) } }
            return Entry(food: food, name: name, simplified: simplified, synonyms: synonyms,
                         category: food.category.lowercased(),
                         words: SearchIndex.tokens(name + " " + simplified),
                         nameWords: SearchIndex.tokens(name),
                         leadWords: SearchIndex.tokens(name.split(separator: ",").first.map(String.init) ?? name),
                         initials: initials)
        }
    }

    static func tokens(_ text: String) -> [String] {
        text.split(whereSeparator: { !$0.isLetter && !$0.isNumber }).map(String.init)
    }

    static func normalize(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "en_US"))
            .split(whereSeparator: \.isWhitespace)
            .joined(separator: " ")
    }

    func search(_ raw: String, limit: Int = 20) -> [Food] {
        let q = SearchIndex.normalize(raw)
        guard let first = q.first else { return [] }

        var ranked: [(score: Double, index: Int)] = []
        for (index, entry) in entries.enumerated() where entry.initials.contains(first) {
            let s = score(entry, q)
            if s > 0 { ranked.append((s, index)) }
        }
        if ranked.isEmpty { ranked = wordMatches(q) }
        if ranked.isEmpty { ranked = fuzzy(q) }

        return ranked
            .sorted { a, b in
                if a.score != b.score { return a.score > b.score }
                let fa = entries[a.index].food, fb = entries[b.index].food
                // Lower priority numbers are the basic foods (grains, produce, protein); 0 means unset.
                let pa = fa.priority > 0 ? fa.priority : Int.max, pb = fb.priority > 0 ? fb.priority : Int.max
                if pa != pb { return pa < pb }
                return fa.name.count < fb.name.count
            }
            .prefix(limit)
            .map { entries[$0.index].food }
    }

    /// Same order of checks and adjustments as Portion Size's scoreItem.
    private func score(_ e: Entry, _ q: String) -> Double {
        let b = scores.baseScores
        var base = 0.0
        var exactSynonym = false
        if e.synonyms.contains(q) { base = b.exactSynonym; exactSynonym = true }
        else if !e.simplified.isEmpty && e.simplified == q { base = b.exactSimplifiedName }
        else if e.name == q { base = b.exactName }
        else if e.name.hasPrefix(q) { base = b.nameStartsWith }
        else if !e.simplified.isEmpty && e.simplified.hasPrefix(q) { base = b.simplifiedNameStartsWith }
        else if e.synonyms.contains(where: { $0.hasPrefix(q) }) { base = b.synonymStartsWith }
        else if e.name.contains(q) { base = b.nameIncludes }
        else if !e.simplified.isEmpty && e.simplified.contains(q) { base = b.simplifiedNameIncludes }
        else if e.synonyms.contains(where: { $0.contains(q) }) { base = b.synonymIncludes }
        guard base > 0 else { return 0 }

        var s = base
        let common = scores.commonFoodQueryAdjustments
        let singleWord = !q.contains(" ")
        var commonFood = false
        if singleWord {
            commonFood = FoodKeywords.commonProtein.contains { $0.hasPrefix(q) }
                || FoodKeywords.commonProduce.contains { $0.hasPrefix(q) }
        }
        if !commonFood && (FoodKeywords.commonProtein.contains(q) || FoodKeywords.commonProduce.contains(q)) {
            commonFood = true
        }

        if commonFood {
            if FoodKeywords.preferredCategories.contains(e.category) {
                s += exactSynonym ? common.categoryBoost.preferredExactSynonym : common.categoryBoost.preferredOther
            } else if FoodKeywords.ultraDiscouragedCategories.contains(e.category) {
                s += common.categoryPenalty.ultraDiscouraged
            } else if FoodKeywords.otherDiscouragedCategories.contains(e.category) {
                s += common.categoryPenalty.otherDiscouraged
            }
            let nameToCheck = e.simplified.isEmpty ? e.name : e.name + " " + e.simplified
            let derivative = FoodKeywords.derivative.contains { keyword in
                nameToCheck.contains(keyword) && q != keyword && !q.contains(keyword) && !q.contains("dried")
            }
            if derivative { s += common.derivativeKeywordPenalty }
            if FoodKeywords.problematicPhrases.contains(where: { e.name.contains($0) }) { s += common.problematicNamePhrasePenalty }
            let meatlessItem = FoodKeywords.meatless.contains { e.name.contains($0) || (!e.simplified.isEmpty && e.simplified.contains($0)) }
            if meatlessItem && FoodKeywords.meatProtein.contains(where: { q.contains($0) }) { s += common.meatlessItemPenalty }
        } else {
            let queryMentionsBeverage = FoodKeywords.beverage.contains(where: { q.contains($0) })
            let itemIsBeverage = FoodKeywords.beverageCategories.contains(where: { e.category.contains($0) })
            if itemIsBeverage && !queryMentionsBeverage { s += scores.generalAdjustments.beveragePenalty }
        }
        s += SearchIndex.plainness(nameWords: e.nameWords, leadWords: e.leadWords, category: e.category, query: q)
        return max(0, s)
    }

    /// Common sense: the plain food you typed comes before dishes that merely contain it.
    /// "rice" finds "Rice, white, cooked" before "Beef curry with rice".
    static let neutralWords: Set<String> = ["cooked", "raw", "plain", "fresh", "no", "added", "fat", "ns", "as", "to",
                                            "type", "of", "regular", "whole", "boiled", "steamed"]
    static let mixingWords: Set<String> = ["with", "and"]
    static let dishCategories: Set<String> = ["combination foods", "soups", "soup"]
    static let dishQueryWords: Set<String> = ["soup", "stew", "curry", "salad", "sandwich"]

    static func plainness(nameWords: [String], leadWords: [String], category: String, query: String) -> Double {
        let queryWords = Set(tokens(query))
        var forms = queryWords
        for w in queryWords {
            forms.insert(w + "s")
            if w.hasSuffix("s") { forms.insert(String(w.dropLast())) }
        }
        var adjustment = 0.0
        // The name starts with what you typed: "Rice, ..." for "rice" or "white rice".
        if !leadWords.isEmpty && leadWords.allSatisfy(forms.contains) { adjustment += 150 }
        // A dish ("with", "and") you didn't ask for.
        if nameWords.contains(where: { mixingWords.contains($0) && !queryWords.contains($0) }) { adjustment -= 200 }
        if dishCategories.contains(category) && queryWords.isDisjoint(with: dishQueryWords) { adjustment -= 150 }
        // Each extra qualifier makes it a little less likely to be the one you meant.
        let extras = nameWords.filter { !queryWords.contains($0) && !neutralWords.contains($0) && !mixingWords.contains($0) }
        adjustment -= 25 * Double(min(extras.count, 8))
        // Each word you typed that appears in the name.
        adjustment += 30 * Double(queryWords.filter { nameWords.contains($0) }.count)
        return adjustment
    }

    /// Multi-word queries in any order: "apple fuji" finds "Apple, fuji, raw".
    private func wordMatches(_ q: String) -> [(score: Double, index: Int)] {
        let tokens = q.split(separator: " ").map(String.init)
        guard tokens.count > 1 else { return [] }
        var result: [(score: Double, index: Int)] = []
        for (index, e) in entries.enumerated() {
            let all = tokens.allSatisfy { t in e.words.contains { $0.hasPrefix(t) } || e.synonyms.contains { $0.contains(t) } }
            if all { result.append((100, index)) }
        }
        return result
    }

    /// Typo tolerance: every query word within one or two edits of a word in the name.
    private func fuzzy(_ q: String) -> [(score: Double, index: Int)] {
        let tokens = q.split(separator: " ").map(String.init).filter { $0.count >= 3 }
        guard !tokens.isEmpty else { return [] }
        var result: [(score: Double, index: Int)] = []
        for (index, e) in entries.enumerated() {
            var total = 0
            let ok = tokens.allSatisfy { token in
                let allowed = token.count >= 7 ? 2 : 1
                let best = e.words.lazy
                    .filter { abs($0.count - token.count) <= allowed }
                    .map { SearchIndex.distance($0, token) }
                    .min() ?? 99
                total += best
                return best <= allowed
            }
            if ok { result.append((50 - Double(total) * 10, index)) }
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
            .replacingOccurrences(of: "\n", with: ",")
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
    }
}
