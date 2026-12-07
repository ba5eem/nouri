import SwiftUI

/// Pip, the little butter-colored companion. Pip hops, sways and blinks, reacts to meals,
/// and is never sad and never scolds.
struct PipView: View {
    enum Mood: Sendable { case asleep, calm, content, delighted }

    var mood: Mood = .calm
    var size: CGFloat = 56
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var poked = Date.distantPast

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: reduceMotion)) { context in
            let t = reduceMotion ? 0 : context.date.timeIntervalSinceReferenceDate
            let m = motion(t, sincePoke: context.date.timeIntervalSince(poked))
            ZStack {
                Ellipse()
                    .fill(Color.black.opacity(0.08))
                    .frame(width: size * (0.7 - m.lift * 0.25), height: size * 0.12)
                    .offset(y: size * 0.52)
                ZStack {
                    SoftShape(kind: .puff, seed: 7, wobble: 0.025, phase: t * 0.6)
                        .fill(Color(hex: 0xE9C566))
                        .offset(y: size * 0.05)
                    SoftShape(kind: .puff, seed: 7, wobble: 0.025, phase: t * 0.6)
                        .fill(Palette.butter)
                    PipFace(mood: mood, blink: m.blink)
                }
                .frame(width: size, height: size)
                .scaleEffect(x: m.squashX, y: m.squashY, anchor: .bottom)
                .rotationEffect(.degrees(m.sway), anchor: .bottom)
                .offset(y: -m.lift * size)
                if mood == .asleep && !reduceMotion {
                    Zzz(t: t, size: size)
                }
            }
            .frame(width: size, height: size)
        }
        .contentShape(Rectangle())
        .onTapGesture {
            poked = .now
            Haptics.drop(amount: 0.4)
        }
        .accessibilityElement()
        .accessibilityLabel(label)
        .accessibilityAddTraits(.isButton)
        .accessibilityHint("Say hello to Pip")
    }

    private struct PipMotion { var lift = 0.0, squashX = 1.0, squashY = 1.0, sway = 0.0, blink = false }

    /// Hops, squash-and-stretch, a gentle sway and blinks. Faster and higher when delighted or poked.
    private func motion(_ t: Double, sincePoke: Double) -> PipMotion {
        var m = PipMotion()
        guard !reduceMotion else { return m }
        if mood == .asleep {
            let breathe = sin(t * 2 * .pi / 3.6)
            m.squashX = 1 + breathe * 0.025
            m.squashY = 1 - breathe * 0.025
            m.sway = sin(t * 0.9) * 2
            return m
        }
        let period: Double = mood == .delighted ? 1.1 : (mood == .content ? 2.6 : 3.4)
        let height: Double = mood == .delighted ? 0.16 : 0.09
        let poke = sincePoke < 0.6
        let cycle = poke ? sincePoke : t.truncatingRemainder(dividingBy: period)
        let hopLength = 0.5
        if cycle < hopLength {
            let p = cycle / hopLength
            m.lift = sin(p * .pi) * (poke ? 0.22 : height)
            // Stretch in the air, squash on take-off and landing.
            let edge = max(0, 1 - min(p, 1 - p) * 8)
            m.squashY = 1 + m.lift * 0.6 - edge * 0.08
            m.squashX = 1 - m.lift * 0.4 + edge * 0.08
        } else {
            let settle = sin(t * 2 * .pi / 2.4) * 0.015
            m.squashY = 1 + settle
            m.squashX = 1 - settle
        }
        m.sway = sin(t * 1.4) * 4
        m.blink = t.truncatingRemainder(dividingBy: 4.3) < 0.14
        return m
    }

    private var label: String {
        switch mood {
        case .asleep: return "Pip is asleep"
        case .calm: return "Pip"
        case .content: return "Pip looks happy"
        case .delighted: return "Pip is delighted"
        }
    }
}

private struct Zzz: View {
    let t: Double
    let size: CGFloat

    var body: some View {
        ZStack {
            ForEach(0..<3, id: \.self) { i in
                let p = (t / 3 + Double(i) / 3).truncatingRemainder(dividingBy: 1)
                Text("z")
                    .font(.system(size: size * (0.18 + p * 0.14), weight: .bold, design: .rounded))
                    .foregroundStyle(Palette.ink2.opacity(1 - p))
                    .offset(x: size * (0.4 + p * 0.25), y: -size * (0.25 + p * 0.55))
            }
        }
        .accessibilityHidden(true)
    }
}

private struct PipFace: View {
    let mood: PipView.Mood
    let blink: Bool

    var body: some View {
        Canvas { ctx, canvasSize in
            let r = canvasSize.width / 2
            let c = CGPoint(x: r, y: r)
            let ink = GraphicsContext.Shading.color(Color(hex: 0x3B2F12))
            let eyeR = 0.09 * r
            let eyes = [CGPoint(x: c.x - 0.28 * r, y: c.y - 0.08 * r), CGPoint(x: c.x + 0.28 * r, y: c.y - 0.08 * r)]
            let line = StrokeStyle(lineWidth: max(1.5, r * 0.07), lineCap: .round)

            func closedEyes() {
                for e in eyes {
                    var p = Path()
                    p.addArc(center: e, radius: eyeR, startAngle: .degrees(20), endAngle: .degrees(160), clockwise: false)
                    ctx.stroke(p, with: ink, style: line)
                }
            }

            switch mood {
            case .asleep:
                closedEyes()
                ctx.fill(Path(ellipseIn: CGRect(x: c.x - 0.05 * r, y: c.y + 0.2 * r, width: 0.1 * r, height: 0.1 * r)), with: ink)
            case .calm, .content:
                if blink {
                    closedEyes()
                } else {
                    for e in eyes {
                        ctx.fill(Path(ellipseIn: CGRect(x: e.x - eyeR, y: e.y - eyeR, width: eyeR * 2, height: eyeR * 2)), with: ink)
                    }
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
    HStack(spacing: 24) {
        PipView(mood: .asleep)
        PipView(mood: .calm)
        PipView(mood: .content)
        PipView(mood: .delighted)
    }
    .padding(40)
    .background(Palette.canvas)
}
