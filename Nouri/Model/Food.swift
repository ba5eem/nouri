import Foundation

/// A household portion from the USDA FNDDS data, e.g. "1 cup, sliced" = 150 g.
struct Portion: Hashable, Sendable, Identifiable {
    var label: String
    var grams: Double
    var id: String { "\(label)-\(grams)" }

    /// Typed-in grams: label "g", 1 g per unit, quantity = grams.
    static let gramsLabel = "g"
    static let gram = Portion(label: gramsLabel, grams: 1)
}

extension Portion: Decodable {
    // Stored as ["1 cup", 150] in foods.json.
    init(from decoder: Decoder) throws {
        var container = try decoder.unkeyedContainer()
        label = try container.decode(String.self)
        grams = try container.decode(Double.self)
    }
}

/// A food from the bundled USDA FNDDS database. Nutrition is per 100 g.
struct Food: Identifiable, Sendable {
    let id: Int
    let name: String
    let synonyms: [String]
    let category: String
    let foodType: String
    /// Size comparison from the source data, e.g. "Tennis Ball".
    let sizeTemplate: String
    let priority: Int
    let per100g: Nutrients
    let portions: [Portion]
    /// USDA simplified name, e.g. "milk". Used for ranking.
    var simplifiedName: String = ""

    var defaultPortion: Portion {
        portions.first ?? Portion(label: "100 g", grams: 100)
    }

    var group: FoodGroup { per100g.dominantGroup ?? .other }

    /// Keyword classification carried over from Portion Size.
    var kind: FoodKind { FoodKeywords.kind(name: name, simplifiedName: simplifiedName, category: category) }

    /// A friendly size comparison, when the data has one.
    var sizeHint: String? {
        let hints: [String: String] = [
            "Tennis Ball": "about a tennis ball", "Baseball": "about a baseball",
            "Softball": "about a softball", "Deck Of Cards": "about a deck of cards",
            "Matchbox": "about a matchbox", "Checkbook": "about a checkbook",
            "PokerChip": "about a poker chip", "Ping Pong Ball": "about a ping-pong ball",
            "PoolBall": "about a pool ball", "HockeyPuck": "about a hockey puck",
            "ComputerMouse": "about a computer mouse", "CD": "about a CD",
            "CD Case": "about a CD case", "6 Dice In A Row": "about six dice in a row",
            "Pencil": "about a pencil", "Avocado": "about an avocado",
            "Bowl": "about a bowl", "8 Oz Cup": "about an 8 oz cup",
            "coffeeMugs": "about a coffee mug", "wineGlasses": "about a wine glass",
            "cocktailGlasses": "about a cocktail glass"
        ]
        return hints[sizeTemplate]
    }
}

extension Food: Hashable {
    static func == (lhs: Food, rhs: Food) -> Bool { lhs.id == rhs.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}

extension Food: Decodable {
    enum CodingKeys: String, CodingKey {
        case id
        case name = "n"
        case simplifiedName = "sn"
        case synonyms = "s"
        case category = "c"
        case foodType = "t"
        case sizeTemplate = "z"
        case priority = "p"
        case calories = "cal"
        case fruit = "fr"
        case vegetables = "veg"
        case grains = "gr"
        case protein = "pro"
        case dairy = "dai"
        case saturatedFat = "sf"
        case addedSugar = "as"
        case portions = "po"
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let id = try c.decode(Int.self, forKey: .id)
        let name = try c.decode(String.self, forKey: .name)
        let nutrients = Nutrients(
            calories: try c.decodeIfPresent(Double.self, forKey: .calories) ?? 0,
            fruit: try c.decodeIfPresent(Double.self, forKey: .fruit) ?? 0,
            vegetables: try c.decodeIfPresent(Double.self, forKey: .vegetables) ?? 0,
            grains: try c.decodeIfPresent(Double.self, forKey: .grains) ?? 0,
            protein: try c.decodeIfPresent(Double.self, forKey: .protein) ?? 0,
            dairy: try c.decodeIfPresent(Double.self, forKey: .dairy) ?? 0,
            saturatedFat: try c.decodeIfPresent(Double.self, forKey: .saturatedFat) ?? 0,
            addedSugar: try c.decodeIfPresent(Double.self, forKey: .addedSugar) ?? 0
        )
        self.init(
            id: id,
            name: name,
            synonyms: try c.decodeIfPresent([String].self, forKey: .synonyms) ?? [],
            category: try c.decodeIfPresent(String.self, forKey: .category) ?? "",
            foodType: try c.decodeIfPresent(String.self, forKey: .foodType) ?? "",
            sizeTemplate: try c.decodeIfPresent(String.self, forKey: .sizeTemplate) ?? "",
            priority: try c.decodeIfPresent(Int.self, forKey: .priority) ?? 0,
            per100g: nutrients,
            // A serving that weighs nothing would log nothing; skip any that slip through (#28).
            portions: (try c.decodeIfPresent([Portion].self, forKey: .portions) ?? []).filter { $0.grams.isFinite && $0.grams > 0 },
            simplifiedName: try c.decodeIfPresent(String.self, forKey: .simplifiedName) ?? ""
        )
    }
}
