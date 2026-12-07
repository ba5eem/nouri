import Foundation

enum FoodKind: String, Sendable {
    case beverage, meatProtein, meatless, other
}

/// Keyword lists from Portion Size's app-config.js, used to classify foods and tune search.
enum FoodKeywords {
    static let beverage = ["beverage", "drink", "juice", "nectar", "soda", "tea", "coffee", "shake", "smoothie", "milk",
                           "water", "latte", "cappuccino", "espresso", "cordial", "squash"]
    static let meatProtein = ["chicken", "beef", "turkey", "pork", "lamb", "veal", "ham", "bacon", "steak", "mince",
                              "prawns", "hamburger", "patty"]
    static let meatless = ["meatless", "vegetarian", "vegan", "plant-based", "mock", "imitation", "faux",
                           "veggie chicken", "chik'n"]

    // Used by the tuned ranking (tests/unit_testing/perform-search-test-search.js).
    static let commonProtein = ["chicken", "beef", "turkey", "pork", "fish", "salmon", "tuna", "egg", "eggs", "cod",
                                "shrimp", "lamb", "veal", "ham", "bacon", "steak", "mince", "prawns", "tilapia", "trout",
                                "sardines", "mackerel", "tofu", "tempeh", "lentils", "beans", "chickpeas", "hamburger", "patty"]
    static let commonProduce = ["apple", "banana", "orange", "strawberry", "grape", "blueberry", "raspberry", "broccoli",
                                "spinach", "carrot", "potato", "onion", "tomato", "lettuce", "cucumber", "pepper", "zucchini",
                                "avocado", "mango", "pineapple", "pear", "peach", "plum", "kiwi", "cabbage", "cauliflower",
                                "asparagus", "garlic"]
    static let preferredCategories: Set<String> = ["fruit", "fruits", "vegetable", "vegetables", "protein", "grain", "grains",
                                                   "dairy", "meat", "meats", "poultry", "fish & seafood", "egg", "eggs", "legume",
                                                   "legumes", "nuts & seed", "nuts & seeds", "beef products"]
    static let ultraDiscouragedCategories: Set<String> = ["beverage", "beverages", "snack", "snacks", "dessert", "desserts",
                                                          "sweet", "sweets", "candy", "sugar sweet toppings dessert and candy",
                                                          "combination food", "combination foods", "prepared meal",
                                                          "prepared meals", "soup", "soups", "sandwich", "sandwiches",
                                                          "fast food", "fast foods"]
    static let otherDiscouragedCategories: Set<String> = ["baked good", "baked goods", "fats condiments sauces & dressings"]
    static let derivative = ["nectar", "juice", "drink", "cocktail", "smoothie", "powder", "extract", "essence", "flavoring",
                             "seasoning", "candied", "glazed", "syrup", "jam", "jelly", "preserve", "dried", "chips", "sauce",
                             "puree", "canned", "wrap", "on bun", "with condiments"]
    static let problematicPhrases = ["for use with vegetables", "for use with", "guideline amount per"]
    static let beverageCategories = ["beverage", "beverages", "drinks", "juices"]

    static func kind(name: String, simplifiedName: String, category: String) -> FoodKind {
        let text = (name + " " + simplifiedName).lowercased()
        let cat = category.lowercased()
        if meatless.contains(where: { text.contains($0) }) { return .meatless }
        if beverageCategories.contains(where: { cat.contains($0) }) || beverage.contains(where: { containsWord(text, $0) }) {
            return .beverage
        }
        if meatProtein.contains(where: { containsWord(text, $0) }) { return .meatProtein }
        return .other
    }

    /// Whole-word check, so "ham" doesn't match "hamburger bun" and "tea" doesn't match "steak".
    static func containsWord(_ text: String, _ word: String) -> Bool {
        var searchRange = text.startIndex..<text.endIndex
        while let r = text.range(of: word, range: searchRange) {
            let beforeOK = r.lowerBound == text.startIndex || !text[text.index(before: r.lowerBound)].isLetter
            let afterOK = r.upperBound == text.endIndex || !text[r.upperBound].isLetter
            if beforeOK && afterOK { return true }
            searchRange = r.upperBound..<text.endIndex
        }
        return false
    }
}
