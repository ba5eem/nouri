import Foundation

/// Each Pip character has its own voice (#77). Always kind, never about amounts, never sad.
extension PipCharacter {
    /// Shown in the look picker.
    var personality: String {
        switch self {
        case .puff: return "Bubbly"
        case .blossom: return "Gentle"
        case .heart: return "Cheerful"
        case .pebble: return "Calm"
        }
    }

    /// What Pip says when tapped.
    var tapLines: [String] {
        switch self {
        case .puff:
            return ["Yum!", "Hi hi hi!", "Hehe, that tickles!", "Snack o’clock?!", "Boop!", "Food is SO fun!",
                    "Wiggle wiggle!", "Mmm, crunchy!", "Ooh, what’s next?", "Let’s eat a rainbow!"]
        case .blossom:
            return ["Hello, sunshine.", "Your plate is blooming.", "Little seeds, big days.", "Let’s eat a rainbow.",
                    "Smell the basil.", "Every meal is a garden.", "You’re growing lovely things.", "Hi, friend."]
        case .heart:
            return ["Hi friend!", "You’re doing great!", "I like your style.", "So happy you’re here!",
                    "You’re a treat!", "Big hug!", "Proud of you!", "Hello, you!"]
        case .pebble:
            return ["Hello.", "Solid choice. Like me.", "I’m rock steady.", "Boop. Calmly.", "Food is good. Agreed.",
                    "No rush.", "I’ve been here a while.", "Nice to see you. Truly."]
        }
    }

    /// When a sleeping Pip is tapped.
    var sleepyLines: [String] {
        switch self {
        case .puff: return ["*yawn* Hi!!", "Was I snoring?", "Five more minutes…"]
        case .blossom: return ["*stretches petals*", "Mm, still dewy…", "Sleeping like a seed."]
        case .heart: return ["*yawn* Hi, love!", "Dreaming of you… and toast.", "Five more minutes?"]
        case .pebble: return ["…", "Rocks nap a lot.", "Still asleep. Mostly."]
        }
    }

    /// How Pip starts an Ask Pip answer.
    func opener(_ tone: AskPip.Tone) -> String {
        switch (self, tone) {
        case (.puff, .plenty): return "Woohoo!!"
        case (.puff, .partway): return "Ooh, nice!"
        case (.puff, .open): return "Ooh, ideas!"
        case (.blossom, .plenty): return "Look at you bloom."
        case (.blossom, .partway): return "Growing nicely."
        case (.blossom, .open): return "Plenty of room to grow."
        case (.heart, .plenty): return "So proud of you!"
        case (.heart, .partway): return "You’re doing lovely!"
        case (.heart, .open): return "No rush, friend!"
        case (.pebble, .plenty): return "Nailed it. Calmly."
        case (.pebble, .partway): return "Steady progress."
        case (.pebble, .open): return "Still early. Rocks are patient."
        }
    }
}

/// Ask Pip (#76): preset questions answered from what was logged today. All on the phone.
enum AskPip {
    enum Question: String, CaseIterable, Identifiable, Sendable {
        case vegetables, fruit, protein, roundOut

        var id: String { rawValue }

        var text: String {
            switch self {
            case .vegetables: return "Have I had enough veggies?"
            case .fruit: return "Fruit today?"
            case .protein: return "Protein?"
            case .roundOut: return "What would round out today?"
            }
        }

        var group: FoodGroup? {
            switch self {
            case .vegetables: return .vegetables
            case .fruit: return .fruit
            case .protein: return .protein
            case .roundOut: return nil
            }
        }
    }

    enum Tone: Sendable { case plenty, partway, open }

    struct Answer: Equatable, Sendable {
        var tone: Tone
        var text: String
        /// For the curious: "1.2 of 2.5 cup-eq." Empty when not about one group.
        var detail: String
        var group: FoodGroup?
    }

    static func ideas(for group: FoodGroup) -> [String] {
        switch group {
        case .vegetables: return ["a handful of baby carrots", "some greens with dinner", "a little side salad",
                                  "roasted veggies", "cucumber slices"]
        case .fruit: return ["a banana", "a bowl of berries", "a crisp apple", "some mango", "a few grapes"]
        case .protein: return ["an egg", "a scoop of beans", "a piece of fish", "some tofu", "a handful of nuts"]
        case .dairy: return ["a yogurt", "a glass of milk", "a slice of cheese", "a latte"]
        case .grains: return ["a slice of whole-grain toast", "some rice", "a bowl of oats", "a tortilla"]
        case .other: return ["something you love"]
        }
    }

    static func tone(eaten: Double, target: Double) -> Tone {
        guard target > 0 else { return .plenty }
        let ratio = eaten / target
        if ratio >= 1 { return .plenty }
        if ratio >= 0.4 { return .partway }
        return .open
    }

    private static func phrase(_ group: FoodGroup) -> String {
        switch group {
        case .vegetables: return "veggies"
        case .fruit: return "fruit"
        case .protein: return "protein"
        case .dairy: return "dairy"
        case .grains: return "grains"
        case .other: return "treats"
        }
    }

    private static func amount(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(0...1)))
    }

    /// `seed` picks the idea, so the same day gives the same suggestion.
    static func answer(_ question: Question, total: Nutrients, targets: PlateTargets,
                       character: PipCharacter, seed: Int = 0) -> Answer {
        if let group = question.group {
            return answer(for: group, total: total, targets: targets, character: character, seed: seed)
        }
        // Round out: the group with the most room left, as a nice idea.
        let room = FoodGroup.plateGroups
            .map { ($0, targets.amount(for: $0) > 0 ? total.amount(for: $0) / targets.amount(for: $0) : 1) }
            .filter { $0.1 < 1 }
            .min { $0.1 < $1.1 }
        guard let group = room?.0 else {
            return Answer(tone: .plenty,
                          text: character.opener(.plenty) + " Every food group showed up today. What a plate!",
                          detail: "", group: nil)
        }
        let idea = pick(ideas(for: group), seed)
        let text: String
        if total.calories <= 0 && FoodGroup.plateGroups.allSatisfy({ total.amount(for: $0) <= 0 }) {
            text = character.opener(.open) + " Nothing logged yet, so it’s all possibilities. Maybe start with \(idea)?"
        } else {
            text = character.opener(.partway) + " \(idea.prefix(1).uppercased() + idea.dropFirst()) would add some \(phrase(group)) to today."
        }
        return Answer(tone: .partway, text: text, detail: detail(group, total: total, targets: targets), group: group)
    }

    private static func answer(for group: FoodGroup, total: Nutrients, targets: PlateTargets,
                               character: PipCharacter, seed: Int) -> Answer {
        let eaten = total.amount(for: group), target = targets.amount(for: group)
        let tone = tone(eaten: eaten, target: target)
        let idea = pick(ideas(for: group), seed)
        let body: String
        switch tone {
        case .plenty: body = "You’ve had lovely \(phrase(group)) today."
        case .partway: body = "Some \(phrase(group)) already. \(idea.prefix(1).uppercased() + idea.dropFirst()) would top it up."
        case .open: body = "How about \(idea)? It’d be a tasty start on \(phrase(group))."
        }
        return Answer(tone: tone, text: character.opener(tone) + " " + body,
                      detail: detail(group, total: total, targets: targets), group: group)
    }

    private static func detail(_ group: FoodGroup, total: Nutrients, targets: PlateTargets) -> String {
        "\(group.name): \(amount(total.amount(for: group))) of \(amount(targets.amount(for: group))) \(group.unit) today"
    }

    private static func pick(_ list: [String], _ seed: Int) -> String {
        list[((seed % list.count) + list.count) % list.count]
    }
}
