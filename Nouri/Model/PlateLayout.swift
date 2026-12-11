import Foundation

/// Deterministic random numbers (SplitMix64), so a day's plate always looks the same.
struct SeededRandom: RandomNumberGenerator {
    private var state: UInt64
    init(seed: UInt64) { state = seed &+ 0x9E37_79B9_7F4A_7C15 }
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
    mutating func nextDouble() -> Double { Double(next() >> 11) / Double(1 << 53) }
    mutating func double(in range: ClosedRange<Double>) -> Double {
        range.lowerBound + nextDouble() * (range.upperBound - range.lowerBound)
    }
}

struct PlateItem: Hashable, Sendable {
    let id: String
    let group: FoodGroup
    let amount: Double
}

/// Where a shape sits on the plate, in units of the plate radius (center = 0,0).
struct PlateShapePlacement: Identifiable, Hashable, Sendable {
    let id: String
    let group: FoodGroup
    let x: Double
    let y: Double
    let radius: Double
    let rotation: Double
    let seed: UInt64
}

enum PlateLayout {
    /// Places shapes in the order they were eaten, spiralling out from the center,
    /// then centers the whole composition. Earlier shapes keep their spot when new ones arrive.
    static func layout(_ items: [PlateItem], seed: UInt64) -> [PlateShapePlacement] {
        var placed: [(x: Double, y: Double, r: Double)] = []
        var result: [PlateShapePlacement] = []
        for (index, item) in items.enumerated() {
            var rng = SeededRandom(seed: seed &+ UInt64(index) &* 7919)
            let r = 0.25 * sqrt(min(1.6, max(0.18, item.amount)))
            var spot: (Double, Double)? = nil
            for step in 0..<700 {
                let angle = step < 5 ? rng.double(in: 0...(2 * .pi)) : Double(step) * 0.5 + rng.double(in: 0...0.4)
                let distance: Double
                if step == 0 && placed.isEmpty {
                    distance = 0
                } else {
                    distance = min(0.9 - r, (Double(step) * 0.9 + rng.double(in: 0...3)) / 150)
                }
                let x = distance * cos(angle), y = distance * sin(angle)
                if hypot(x, y) + r > 0.93 { continue }
                if placed.allSatisfy({ hypot(x - $0.x, y - $0.y) > (r + $0.r) * 0.74 }) {
                    spot = (x, y)
                    break
                }
            }
            guard let spot else { continue }
            let (x, y) = spot
            placed.append((x, y, r))
            result.append(PlateShapePlacement(
                id: item.id, group: item.group, x: x, y: y, radius: r,
                rotation: rng.double(in: -14...14), seed: seed &+ UInt64(index) &+ 1
            ))
        }
        guard !result.isEmpty else { return [] }
        let weight = result.reduce(0) { $0 + $1.radius * $1.radius }
        let mx = result.reduce(0) { $0 + $1.x * $1.radius * $1.radius } / weight
        let my = result.reduce(0) { $0 + $1.y * $1.radius * $1.radius } / weight
        return result.map {
            PlateShapePlacement(id: $0.id, group: $0.group, x: $0.x - mx, y: $0.y - my,
                                radius: $0.radius, rotation: $0.rotation, seed: $0.seed)
        }
    }

    /// Plate items for foods in the order they were eaten.
    static func items(for foods: [LoggedFood]) -> [PlateItem] {
        foods.flatMap { food in
            food.nutrients.plateAmounts().map { group, amount in
                PlateItem(id: "\(food.id.uuidString)-\(group.rawValue)", group: group, amount: amount)
            }
        }
    }

    /// Stable seed for a calendar day.
    static func seed(for day: Date) -> UInt64 {
        let c = Calendar.current.dateComponents([.year, .month, .day], from: day)
        let year: Int = (c.year ?? 0) * 10_000
        let month: Int = (c.month ?? 0) * 100
        return UInt64(year + month + (c.day ?? 0))
    }
}

extension Int {
    /// A shape seed for any ID, including the negative IDs of My foods (#78).
    /// Positive IDs keep the seed they always had.
    var shapeSeed: UInt64 { UInt64(bitPattern: Int64(self)) }
}
