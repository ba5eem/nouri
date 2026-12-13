import SwiftUI

/// Slow rolling hills behind Today, tinted by the current meal. Kept dim in dark mode so the text over them reads (#136). Loops of 11.4, 12 and 12.3 s never line up.
struct HillsBackground: View {
    var tint: Color
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: reduceMotion)) { context in
            let t = reduceMotion ? 0 : context.date.timeIntervalSinceReferenceDate
            Canvas { ctx, size in
                let layers: [(period: Double, height: Double, amp: Double, opacity: Double)] = [
                    (11.4, 0.70, 0.035, 0.35), (12.0, 0.78, 0.03, 0.55), (12.3, 0.86, 0.025, 0.85)
                ]
                for (i, layer) in layers.enumerated() {
                    let phase = t / layer.period * 2 * .pi + Double(i)
                    var path = Path()
                    path.move(to: CGPoint(x: 0, y: size.height))
                    let steps = 48
                    for s in 0...steps {
                        let x = Double(s) / Double(steps)
                        let y = layer.height + layer.amp * sin(x * 2 * .pi * 0.9 + phase) + layer.amp * 0.5 * sin(x * 2 * .pi * 1.7 - phase)
                        path.addLine(to: CGPoint(x: x * size.width, y: y * size.height))
                    }
                    path.addLine(to: CGPoint(x: size.width, y: size.height))
                    path.closeSubpath()
                    ctx.fill(path, with: .color(tint.opacity(layer.opacity * (scheme == .dark ? 0.25 : 0.55))))
                }
            }
        }
        .background(Palette.canvas)
        .ignoresSafeArea()
        .accessibilityHidden(true)
        .animation(Motion.gentle, value: tint)
    }
}
