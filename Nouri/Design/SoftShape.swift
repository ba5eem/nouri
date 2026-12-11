import SwiftUI

/// Nouri's shape grammar: soft polar forms plus three drawn paths.
/// r(θ) = inner + (1 − inner) · ((1 + cos nθ) / 2)^k, with a tiny seeded wobble so no two shapes are identical.
struct SoftShape: Shape {
    enum Kind: String, CaseIterable, Sendable {
        case blossom, clover, sunny, pebble, puff, sun, sunSmall, blossomSmall, twinkle
        case drop, arch, crescent, heart

        /// (lobes, inner radius, rounding)
        var polar: (n: Int, inner: Double, rounding: Double)? {
            switch self {
            case .blossom: return (6, 0.6, 0.9)
            case .clover: return (4, 0.5, 0.8)
            case .sunny: return (12, 0.86, 0.55)
            case .pebble: return (3, 0.84, 0.45)
            case .puff: return (8, 0.86, 0.85)
            case .sun: return (16, 0.88, 0.6)
            case .sunSmall: return (10, 0.82, 0.6)
            case .blossomSmall: return (5, 0.6, 0.75)
            case .twinkle: return (4, 0.32, 0.05)
            case .drop, .arch, .crescent, .heart: return nil
            }
        }
    }

    var kind: Kind
    var seed: UInt64 = 0
    var wobble: Double = 0.03
    /// Rotates the wobble over time for a gentle "breathing" edge.
    var phase: Double = 0

    var animatableData: Double {
        get { phase }
        set { phase = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let size = min(rect.width, rect.height) / 2
        let center = CGPoint(x: rect.midX, y: rect.midY)
        if let polar = kind.polar {
            return polarPath(polar, center: center, size: size)
        }
        return drawnPath(center: center, size: size)
    }

    private func polarPath(_ p: (n: Int, inner: Double, rounding: Double), center: CGPoint, size: CGFloat) -> Path {
        var rng = SeededRandom(seed: seed)
        let ph0 = rng.double(in: 0...(2 * .pi)) + phase
        let ph1 = rng.double(in: 0...(2 * .pi)) - phase * 0.7
        let k = 0.35 + (1 - p.rounding) * 2.4
        let samples = max(120, p.n * 24)
        var path = Path()
        for i in 0...samples {
            let t = Double(i) / Double(samples) * 2 * .pi
            let lobe = pow((1 + cos(Double(p.n) * t)) / 2, k)
            var r = p.inner + (1 - p.inner) * lobe
            r *= 1 + wobble * (0.6 * sin(2 * t + ph0) + 0.4 * sin(3 * t + ph1))
            let point = CGPoint(x: center.x + CGFloat(r * sin(t)) * size,
                                y: center.y - CGFloat(r * cos(t)) * size)
            if i == 0 { path.move(to: point) } else { path.addLine(to: point) }
        }
        path.closeSubpath()
        return path
    }

    private func drawnPath(center: CGPoint, size: CGFloat) -> Path {
        func pt(_ x: Double, _ y: Double) -> CGPoint {
            CGPoint(x: center.x + CGFloat(x) * size, y: center.y + CGFloat(y) * size)
        }
        var path = Path()
        switch kind {
        case .drop:
            path.move(to: pt(0, -1))
            path.addCurve(to: pt(0.8, 0.3), control1: pt(0.45, -0.45), control2: pt(0.8, -0.05))
            path.addCurve(to: pt(0, 1), control1: pt(0.8, 0.72), control2: pt(0.42, 1))
            path.addCurve(to: pt(-0.8, 0.3), control1: pt(-0.42, 1), control2: pt(-0.8, 0.72))
            path.addCurve(to: pt(0, -1), control1: pt(-0.8, -0.05), control2: pt(-0.45, -0.45))
        case .heart:
            // A plump heart with room for Pip's face.
            path.move(to: pt(0, -0.48))
            path.addCurve(to: pt(-0.96, -0.3), control1: pt(-0.16, -1.0), control2: pt(-0.88, -1.0))
            path.addCurve(to: pt(0, 0.95), control1: pt(-1.04, 0.28), control2: pt(-0.34, 0.62))
            path.addCurve(to: pt(0.96, -0.3), control1: pt(0.34, 0.62), control2: pt(1.04, 0.28))
            path.addCurve(to: pt(0, -0.48), control1: pt(0.88, -1.0), control2: pt(0.16, -1.0))
        case .arch:
            path.move(to: pt(-0.8, 0.75))
            path.addLine(to: pt(-0.8, 0))
            path.addArc(center: pt(0, 0), radius: 0.8 * size, startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false)
            path.addLine(to: pt(0.8, 0.75))
        case .crescent:
            // Outer circle (r .9) minus an offset inner circle (r .7).
            var outer = Path(ellipseIn: CGRect(x: center.x - 0.9 * size, y: center.y - 0.9 * size, width: 1.8 * size, height: 1.8 * size))
            let bite = Path(ellipseIn: CGRect(x: center.x + 0.3 * size - 0.7 * size, y: center.y - 0.32 * size - 0.7 * size,
                                              width: 1.4 * size, height: 1.4 * size))
            outer = outer.subtracting(bite)
            return outer
        default:
            break
        }
        path.closeSubpath()
        return path
    }
}

/// A food-group shape with its signature hard "slab" shadow.
struct GroupShapeView: View {
    let group: FoodGroup
    var seed: UInt64 = 1
    var phase: Double = 0
    var slab: Bool = true

    var body: some View {
        GeometryReader { geo in
            let offset = max(1.5, min(geo.size.width, geo.size.height) * 0.05)
            ZStack {
                if slab {
                    SoftShape(kind: group.shape, seed: seed, phase: phase)
                        .fill(group.swatch.slab)
                        .offset(x: 0, y: offset)
                }
                SoftShape(kind: group.shape, seed: seed, phase: phase)
                    .fill(group.swatch.fill)
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityHidden(true)
    }
}

/// The small glyph that marks a meal slot.
struct MealGlyph: View {
    let meal: Meal
    var size: CGFloat = 22
    var color: Color? = nil

    var body: some View {
        SoftShape(kind: meal.glyph, seed: UInt64(meal.order) + 3, wobble: 0)
            .fill(color ?? meal.color)
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}
