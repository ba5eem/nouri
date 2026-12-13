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

    /// Ways Pip starts an Ask Pip answer. Several per tone so answers don't all sound the same (#110).
    func openers(_ tone: AskPip.Tone) -> [String] {
        switch (self, tone) {
        case (.puff, .plenty): return ["Woohoo!!", "Yesss!", "High five!", "Look at that plate!"]
        case (.puff, .partway): return ["Nice going!", "Getting there!", "Yum, good start!", "Love it!"]
        case (.puff, .open): return ["Fresh start!", "Room for fun!", "All to play for!", "Tummy’s open for business!"]
        case (.blossom, .plenty): return ["Look at you bloom.", "Full bloom today.", "What a garden.", "Beautifully done."]
        case (.blossom, .partway): return ["Growing nicely.", "Little sprouts already.", "Coming along gently.", "A lovely start."]
        case (.blossom, .open): return ["Plenty of room to grow.", "A fresh bed to plant.", "The garden is waiting.", "Soft start, no hurry."]
        case (.heart, .plenty): return ["So proud of you!", "You did it!", "That’s wonderful!", "Big cheers!"]
        case (.heart, .partway): return ["You’re doing lovely!", "Great going!", "Love what you’ve got so far!", "Sweet start!"]
        case (.heart, .open): return ["No rush, friend!", "All good, friend!", "Plenty of day left!", "Here for you!"]
        case (.pebble, .plenty): return ["Nailed it. Calmly.", "Solid.", "Rock-solid day.", "Quietly impressed."]
        case (.pebble, .partway): return ["Steady progress.", "On track.", "Slow and steady.", "Building up nicely."]
        case (.pebble, .open): return ["Still early.", "Rocks are patient.", "Plenty of time.", "No rush at all."]
        }
    }

    /// One opener, chosen by `seed` so the same question on the same day reads the same.
    func opener(_ tone: AskPip.Tone, seed: Int = 0) -> String {
        let list = openers(tone)
        return list[((seed % list.count) + list.count) % list.count]
    }
}

/// Ask Pip (#76): preset questions answered from what the diary holds for today (#87). All on the phone.
/// Pip only talks about foods recorded with amounts, says so when today has none, and never calls a day short.
enum AskPip {
    enum Question: String, CaseIterable, Identifiable, Sendable {
        case vegetables, fruit, protein, grains, dairy, colorful, roundOut

        var id: String { rawValue }

        var text: String {
            switch self {
            case .vegetables: return "Have I had enough veggies?"
            case .fruit: return "Fruit today?"
            case .protein: return "Protein foods?"
            case .grains: return "Grains today?"
            case .dairy: return "Any dairy yet?"
            case .colorful: return "How colorful is my plate?"
            case .roundOut: return "What would round out today?"
            }
        }

        var group: FoodGroup? {
            switch self {
            case .vegetables: return .vegetables
            case .fruit: return .fruit
            case .protein: return .protein
            case .grains: return .grains
            case .dairy: return .dairy
            case .colorful, .roundOut: return nil
            }
        }
    }

    enum Tone: Sendable { case plenty, partway, open }

    struct Answer: Equatable, Sendable {
        var tone: Tone
        var text: String
        /// For the curious: what was counted, in which units, against which amount.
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

    static func tone(recorded: Double, amount: Double) -> Tone {
        guard amount > 0 else { return .open }
        let ratio = recorded / amount
        if ratio >= 1 { return .plenty }
        if ratio >= 0.4 { return .partway }
        return .open
    }

    private static func phrase(_ group: FoodGroup) -> String {
        switch group {
        case .vegetables: return "veggies"
        case .fruit: return "fruit"
        case .protein: return "protein foods"
        case .dairy: return "dairy"
        case .grains: return "grains"
        case .other: return "treats"
        }
    }

    /// Spelled out: protein foods are counted in ounce-equivalents (an egg, a tablespoon of peanut butter),
    /// not grams of protein.
    static func unitName(_ group: FoodGroup) -> String {
        switch group {
        case .fruit, .vegetables, .dairy: return "cup-equivalents"
        case .grains: return "ounce-equivalents"
        case .protein: return "ounce-equivalents of protein foods (not grams of protein)"
        case .other: return ""
        }
    }

    private static func number(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(0...1)))
    }

    private static func capitalized(_ text: String) -> String {
        text.prefix(1).uppercased() + text.dropFirst()
    }

    private static func mealList(_ meals: [Meal]) -> String {
        let names = meals.map { $0.name.lowercased() }
        switch names.count {
        case 0: return ""
        case 1: return names[0]
        default: return names.dropLast().joined(separator: ", ") + " and " + names.last!
        }
    }

    /// `seed` picks the idea, so the same day gives the same suggestion.
    static func answer(_ question: Question, day: DayEvidence, targets: PlateTargets,
                       character: PipCharacter, seed: Int = 0) -> Answer {
        let focus = question.group ?? roomiest(day: day, targets: targets)
        // A group the eating pattern leaves out (paleo, keto) never gets a food idea (#140).
        let idea = focus.flatMap { targets.amount(for: $0) > 0 ? pick(ideas(for: $0), seed) : nil }
        if let group = focus, targets.amount(for: group) == 0 {
            return Answer(tone: .partway,
                          text: character.opener(.partway, seed: seed) + " Your eating pattern leaves out \(phrase(group)), so there’s nothing to aim for here.",
                          detail: day.hasAmounts ? detail(nil, day: day, targets: targets) : "Only foods added to a meal are counted.",
                          group: group)
        }
        // Without foods recorded, Pip can't count anything, and says so.
        guard day.hasAmounts else {
            let why: String
            switch day.kind {
            case .noAmounts:
                why = "Today has \(day.slotsWithoutAmounts == 1 ? "a photo or note" : "photos or notes") but no foods with amounts yet, so I can’t count anything."
            case .skippedOnly:
                why = "No foods recorded today yet, so I can’t count anything."
            default:
                why = "Nothing recorded today yet, so I can’t count anything."
            }
            let suggestion = idea.map { " If you fancy, \($0) could be a tasty start." } ?? ""
            return Answer(tone: .open, text: character.opener(.open, seed: seed) + " " + why + suggestion,
                          detail: "Only foods added to a meal are counted.", group: focus)
        }
        if question == .colorful { return colorful(day: day, targets: targets, character: character, seed: seed) }
        guard let group = focus else {
            // Every group in the plan reached its amount; with paleo or keto that isn't all five (#140).
            let all = FoodGroup.plateGroups.allSatisfy { targets.amount(for: $0) > 0 }
            let text = all ? "Every food group reached its amount in what you’ve recorded today. What a plate!"
                : "Every food group in your eating pattern reached its amount today. What a plate!"
            return Answer(tone: .plenty,
                          text: character.opener(.plenty, seed: seed) + " " + text,
                          detail: detail(nil, day: day, targets: targets), group: nil)
        }
        let recorded = day.total.amount(for: group)
        let tone = tone(recorded: recorded, amount: targets.amount(for: group))
        let body: String
        if question == .roundOut {
            body = "\(capitalized(idea ?? "")) would add some \(phrase(group)) to today."
        } else {
            switch tone {
            case .plenty: body = "What you’ve recorded today already reaches the day’s \(phrase(group))."
            case .partway: body = "Some \(phrase(group)) recorded so far. \(capitalized(idea ?? "")) would top it up."
            case .open:
                body = recorded > 0
                    ? "Just a little \(phrase(group)) recorded so far. How about \(idea ?? "a bite")?"
                    : "No \(phrase(group)) recorded yet today. How about \(idea ?? "a bite")?"
            }
        }
        return Answer(tone: question == .roundOut ? .partway : tone, text: character.opener(question == .roundOut ? .partway : tone, seed: seed) + " " + body,
                      detail: detail(group, day: day, targets: targets), group: group)
    }

    /// How many of the plan's plate groups show up in today's recorded foods (#111). Any amount counts.
    /// Groups the eating pattern leaves out (paleo, keto) are neither counted nor suggested (#140).
    private static func colorful(day: DayEvidence, targets: PlateTargets, character: PipCharacter, seed: Int) -> Answer {
        let groups = FoodGroup.plateGroups.filter { targets.amount(for: $0) > 0 }
        let present = groups.filter { day.total.amount(for: $0) > 0 }
        let whole = groups.count == FoodGroup.plateGroups.count
        let tone: Tone = present.count == groups.count ? .plenty
            : (present.count * 5 >= groups.count * 3 ? .partway : .open)
        let body: String
        if present.count == groups.count {
            body = whole ? "All five food groups are on today’s plate. That’s a rainbow!"
                : "Every food group in your eating pattern is on today’s plate. That’s a rainbow!"
        } else {
            let next = groups.first { !present.contains($0) } ?? .vegetables
            let count = present.count == 0 ? "No food groups" : "\(present.count) of \(groups.count) food groups"
            body = "\(count) \(whole ? "" : "in your eating pattern ")on today’s plate so far. \(capitalized(pick(ideas(for: next), seed))) would add some \(phrase(next))."
        }
        var lines: [String] = []
        if !present.isEmpty { lines.append("On the plate: " + present.map { $0.name.lowercased() }.joined(separator: ", ") + ".") }
        let meals = mealList(day.mealsWithFoods)
        if !meals.isEmpty { lines.append("From the \(day.foodCount) \(day.foodCount == 1 ? "food" : "foods") in your \(meals).") }
        if day.slotsWithoutAmounts > 0 { lines.append("Photos or notes without foods aren’t counted.") }
        return Answer(tone: tone, text: character.opener(tone, seed: seed) + " " + body,
                      detail: lines.joined(separator: " "), group: nil)
    }

    /// The plate group with the most room left, or nil when every group reached its amount.
    private static func roomiest(day: DayEvidence, targets: PlateTargets) -> FoodGroup? {
        guard day.hasAmounts else { return .vegetables }
        return FoodGroup.plateGroups
            .filter { targets.amount(for: $0) > 0 }
            .map { ($0, day.total.amount(for: $0) / targets.amount(for: $0)) }
            .filter { $0.1 < 1 }
            .min { $0.1 < $1.1 }?.0
    }

    private static func detail(_ group: FoodGroup?, day: DayEvidence, targets: PlateTargets) -> String {
        var lines: [String] = []
        if let group {
            lines.append("\(group.name) recorded: \(number(day.total.amount(for: group))) of \(number(targets.amount(for: group))) \(unitName(group)).")
        }
        let meals = mealList(day.mealsWithFoods)
        if !meals.isEmpty { lines.append("From the \(day.foodCount) \(day.foodCount == 1 ? "food" : "foods") in your \(meals).") }
        if day.slotsWithoutAmounts > 0 { lines.append("Photos or notes without foods aren’t counted.") }
        lines.append(targets.isPersonal ? "Compared with your daily amounts." : "Compared with general daily amounts; add your profile for your own.")
        return lines.joined(separator: " ")
    }

    private static func pick(_ list: [String], _ seed: Int) -> String {
        list[((seed % list.count) + list.count) % list.count]
    }
}
