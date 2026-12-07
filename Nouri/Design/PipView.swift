import SwiftUI

/// Pip, the little butter-colored companion. Pip reacts to meals but is never sad and never scolds.
struct PipView: View {
    enum Mood: Sendable { case asleep, calm, content, delighted }

    var mood: Mood = .calm
    var size: CGFloat = 56
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 20, paused: reduceMotion)) { context in
            let t = context.date.timeIntervalSinceReferenceDate
            let breathe = reduceMotion ? 0 : sin(t * 2 * .pi / 4) * 0.02
            ZStack {
                SoftShape(kind: .puff, seed: 7, wobble: 0.02, phase: reduceMotion ? 0 : t * 0.3)
                    .fill(Color(hex: 0xE9C566))
                    .offset(y: size * 0.05)
                SoftShape(kind: .puff, seed: 7, wobble: 0.02, phase: reduceMotion ? 0 : t * 0.3)
                    .fill(Palette.butter)
                face
            }
            .frame(width: size, height: size)
            .scaleEffect(x: 1 - breathe, y: 1 + breathe, anchor: .bottom)
        }
        .accessibilityElement()
        .accessibilityLabel(label)
    }

    private var label: String {
        switch mood {
        case .asleep: return "Pip is asleep"
        case .calm: return "Pip"
        case .content: return "Pip looks happy"
        case .delighted: return "Pip is delighted"
        }
    }

    private var face: some View {
        Canvas { ctx, canvasSize in
            let r = canvasSize.width / 2
            let c = CGPoint(x: r, y: r)
            let ink = GraphicsContext.Shading.color(Color(hex: 0x3B2F12))
            let eyeR = 0.09 * r
            let eyes = [CGPoint(x: c.x - 0.28 * r, y: c.y - 0.08 * r), CGPoint(x: c.x + 0.28 * r, y: c.y - 0.08 * r)]
            let line = StrokeStyle(lineWidth: max(1.5, r * 0.07), lineCap: .round)

            switch mood {
            case .asleep:
                for e in eyes {
                    var p = Path()
                    p.addArc(center: e, radius: eyeR, startAngle: .degrees(20), endAngle: .degrees(160), clockwise: false)
                    ctx.stroke(p, with: ink, style: line)
                }
                ctx.fill(Path(ellipseIn: CGRect(x: c.x - 0.05 * r, y: c.y + 0.2 * r, width: 0.1 * r, height: 0.1 * r)), with: ink)
            case .calm, .content:
                for e in eyes {
                    ctx.fill(Path(ellipseIn: CGRect(x: e.x - eyeR, y: e.y - eyeR, width: eyeR * 2, height: eyeR * 2)), with: ink)
                }
                var smile = Path()
                let width = mood == .content ? 0.2 : 0.13
                smile.move(to: CGPoint(x: c.x - width * r, y: c.y + 0.16 * r))
                smile.addQuadCurve(to: CGPoint(x: c.x + width * r, y: c.y + 0.16 * r),
                                   control: CGPoint(x: c.x, y: c.y + (mood == .content ? 0.34 : 0.26) * r))
                ctx.stroke(smile, with: ink, style: line)
                if mood == .content { blush(ctx, c: c, r: r) }
            case .delighted:
                for e in eyes {
                    var p = Path()
                    p.move(to: CGPoint(x: e.x - eyeR * 1.1, y: e.y + eyeR * 0.5))
                    p.addLine(to: CGPoint(x: e.x, y: e.y - eyeR * 0.7))
                    p.addLine(to: CGPoint(x: e.x + eyeR * 1.1, y: e.y + eyeR * 0.5))
                    ctx.stroke(p, with: ink, style: line)
                }
                var mouth = Path()
                mouth.move(to: CGPoint(x: c.x - 0.2 * r, y: c.y + 0.12 * r))
                mouth.addLine(to: CGPoint(x: c.x + 0.2 * r, y: c.y + 0.12 * r))
                mouth.addQuadCurve(to: CGPoint(x: c.x - 0.2 * r, y: c.y + 0.12 * r), control: CGPoint(x: c.x, y: c.y + 0.5 * r))
                ctx.fill(mouth, with: ink)
                blush(ctx, c: c, r: r)
            }
        }
    }

    private func blush(_ ctx: GraphicsContext, c: CGPoint, r: CGFloat) {
        for dx in [-0.46, 0.46] {
            let rect = CGRect(x: c.x + dx * r - 0.1 * r, y: c.y + 0.08 * r, width: 0.2 * r, height: 0.12 * r)
            ctx.fill(Path(ellipseIn: rect), with: .color(Palette.blush.opacity(0.75)))
        }
    }
}

#Preview {
    HStack {
        PipView(mood: .asleep)
        PipView(mood: .calm)
        PipView(mood: .content)
        PipView(mood: .delighted)
    }
    .padding()
    .background(Palette.canvas)
}
