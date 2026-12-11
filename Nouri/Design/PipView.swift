import SwiftUI

/// Pip, the little butter-colored companion. Pip hops, sways and blinks, reacts to meals,
/// and is never sad and never scolds.
struct PipView: View {
    enum Mood: Sendable { case asleep, calm, content, delighted }

    var mood: Mood = .calm
    var size: CGFloat = 56
    /// Bump to make Pip cheer: a big hop and the delighted face for a few seconds (e.g. after a meal is saved).
    var cheer: Int = 0

    /// Show the occasional thinking bubble. Off for tiny Pips.
    var daydreams: Bool = true

    /// The Pip on the main screens, which a long press can ask about today (#88). Decorative Pips say hello only.
    var askable: Bool = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.pipLook) private var look
    @Environment(\.askPip) private var askPip
    @State private var bubble: PipBubble.Content?
    @State private var bubbleTask: Task<Void, Never>?
    @State private var taps = 0
    @State private var awake = false
    @State private var cheering = false

    /// Mood after reactions: cheering beats everything; a tap wakes a sleeping Pip for a moment.
    private var shownMood: Mood {
        if cheering { return .delighted }
        if mood == .asleep && awake { return .content }
        return mood
    }

    private struct Hop {
        var y: CGFloat = 0
        var sx: CGFloat = 1
        var sy: CGFloat = 1
        var spin: Double = 0
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: reduceMotion)) { context in
            let t = reduceMotion ? 0 : context.date.timeIntervalSinceReferenceDate
            let m = idle(t)
            ZStack {
                Ellipse()
                    .fill(Color.black.opacity(0.08))
                    .frame(width: size * (0.7 - m.lift * 0.5), height: size * 0.12)
                    .offset(y: size * 0.52)
                ZStack {
                    SoftShape(kind: look.shape, seed: 7, wobble: 0.03, phase: t * 0.8)
                        .fill(Color(hex: look.color.hex.shade))
                        .offset(y: size * 0.05)
                    SoftShape(kind: look.shape, seed: 7, wobble: 0.03, phase: t * 0.8)
                        .fill(Color(hex: look.color.hex.body))
                    PipFace(mood: shownMood, blink: m.blink)
                }
                .frame(width: size, height: size)
                .scaleEffect(x: m.squashX, y: m.squashY, anchor: .bottom)
                .rotationEffect(.degrees(m.sway), anchor: .bottom)
                .offset(y: -m.lift * size)
                .keyframeAnimator(initialValue: Hop(), trigger: taps) { view, hop in
                    view
                        .scaleEffect(x: hop.sx, y: hop.sy, anchor: .bottom)
                        .rotationEffect(.degrees(hop.spin))
                        .offset(y: hop.y)
                } keyframes: { _ in
                    KeyframeTrack(\.y) {
                        CubicKeyframe(0, duration: 0.08)
                        CubicKeyframe(-size * (cheering ? 0.55 : 0.35), duration: 0.22)
                        SpringKeyframe(0, duration: 0.45, spring: .bouncy)
                    }
                    KeyframeTrack(\.sy) {
                        CubicKeyframe(0.82, duration: 0.08)
                        CubicKeyframe(1.14, duration: 0.18)
                        CubicKeyframe(0.88, duration: 0.14)
                        SpringKeyframe(1, duration: 0.35, spring: .bouncy)
                    }
                    KeyframeTrack(\.sx) {
                        CubicKeyframe(1.16, duration: 0.08)
                        CubicKeyframe(0.9, duration: 0.18)
                        CubicKeyframe(1.1, duration: 0.14)
                        SpringKeyframe(1, duration: 0.35, spring: .bouncy)
                    }
                    KeyframeTrack(\.spin) {
                        CubicKeyframe(0, duration: 0.1)
                        CubicKeyframe(cheering ? 360 : 0, duration: 0.4)
                        CubicKeyframe(cheering ? 360 : 0, duration: 0.3)
                    }
                }
                if shownMood == .asleep && !reduceMotion {
                    Zzz(t: t, size: size)
                }
            }
            .frame(width: size, height: size)
        }
        .overlay(alignment: .top) {
            if let bubble {
                PipBubble(content: bubble, pipSize: size)
                    .alignmentGuide(.top) { $0[.bottom] + 4 }
                    .transition(reduceMotion ? .opacity : .scale(scale: 0.4, anchor: .bottom).combined(with: .opacity))
                    .allowsHitTesting(false)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture { poke() }
        .onLongPressGesture(minimumDuration: 0.45) { if canAsk { ask() } else { poke() } }
        .onChange(of: cheer) { _, _ in celebrate() }
        .task(id: daydreams && look.daydreams && size >= 36) { await daydream() }
        .accessibilityElement()
        .accessibilityLabel(label)
        .accessibilityAddTraits(.isButton)
        .accessibilityHint(canAsk ? "Say hello to Pip. Use the Ask Pip action for questions about today." : "Say hello to Pip")
        .accessibilityAction { poke() }
        .accessibilityActions {
            // Only offered where it opens the questions.
            if canAsk { Button("Ask Pip") { ask() } }
        }
    }

    private func poke() {
        taps += 1
        Haptics.drop(amount: 0.5)
        let lines = mood == .asleep && !awake ? look.character.sleepyLines : look.character.tapLines
        let line = lines.randomElement() ?? "Hi!"
        show(.say(line))
        let spoken: String = "Pip says: " + line
        AccessibilityNotification.Announcement(spoken).post()
        if mood == .asleep {
            awake = true
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(3))
                awake = false
            }
        }
    }

    private var canAsk: Bool { askable && askPip != nil }

    /// Long press: open Ask Pip (#76), where the app offers it.
    private func ask() {
        guard canAsk, let askPip else { poke(); return }
        taps += 1
        Haptics.drop(amount: 0.8)
        askPip.open()
    }

    /// Shows a bubble for a few seconds, replacing any bubble already showing.
    private func show(_ content: PipBubble.Content, seconds: Double = 2.6) {
        bubbleTask?.cancel()
        withAnimation(reduceMotion ? .easeOut(duration: 0.15) : Motion.bouncy) { bubble = content }
        bubbleTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(seconds))
            guard !Task.isCancelled else { return }
            withAnimation(Motion.gentle) { bubble = nil }
        }
    }

    /// Now and then, an awake Pip daydreams about a food.
    private func daydream() async {
        guard daydreams, look.daydreams, size >= 36 else { return }
        while !Task.isCancelled {
            try? await Task.sleep(for: .seconds(Double.random(in: 25...55)))
            guard !Task.isCancelled else { return }
            if shownMood != .asleep && bubble == nil {
                show(.think(PipLines.foods.randomElement()!), seconds: 3.2)
            }
        }
    }

    private func celebrate() {
        cheering = true
        taps += 1
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(700))
            taps += 1
            try? await Task.sleep(for: .seconds(3))
            cheering = false
        }
    }

    private struct PipMotion { var lift = 0.0, squashX = 1.0, squashY = 1.0, sway = 0.0, blink = false }

    /// Always-on idle motion: sleepy breathing and bobbing, or little hops, sway and blinks when awake.
    private func idle(_ t: Double) -> PipMotion {
        var m = PipMotion()
        guard !reduceMotion else { return m }
        if shownMood == .asleep {
            let breathe = sin(t * 2 * .pi / 3.2)
            m.squashX = 1 + breathe * 0.06
            m.squashY = 1 - breathe * 0.06
            m.lift = max(0, breathe) * 0.02
            m.sway = sin(t * 0.8) * 5
            return m
        }
        let period: Double = shownMood == .delighted ? 1.0 : (shownMood == .content ? 2.2 : 3.0)
        let height: Double = shownMood == .delighted ? 0.2 : 0.12
        let cycle = t.truncatingRemainder(dividingBy: period)
        let hopLength = 0.5
        if cycle < hopLength {
            let p = cycle / hopLength
            m.lift = sin(p * .pi) * height
            let edge = max(0, 1 - min(p, 1 - p) * 8)
            m.squashY = 1 + m.lift * 0.8 - edge * 0.1
            m.squashX = 1 - m.lift * 0.5 + edge * 0.1
        } else {
            let settle = sin(t * 2 * .pi / 2.0) * 0.025
            m.squashY = 1 + settle
            m.squashX = 1 - settle
        }
        m.sway = sin(t * 1.6) * 6
        m.blink = t.truncatingRemainder(dividingBy: 3.7) < 0.14
        return m
    }

    private var label: String {
        switch shownMood {
        case .asleep: return "Pip is asleep"
        case .calm: return "Pip"
        case .content: return "Pip is smiling"
        case .delighted: return "Pip is delighted"
        }
    }
}

/// Pip's look, set once at the root from the profile.
struct PipLook: Equatable, Sendable {
    var character: PipCharacter = .puff
    var color: PipColor = .butter
    /// The person's "Pip daydreams" setting (#58).
    var daydreams: Bool = true

    var shape: SoftShape.Kind {
        switch character {
        case .puff: return .puff
        case .blossom: return .blossom
        case .heart: return .heart
        case .pebble: return .pebble
        }
    }
}

/// Opens Ask Pip. Set at the root; nil where Pip shouldn't open it (inside Ask Pip itself).
struct AskPipAction {
    var open: @MainActor () -> Void
}

private struct AskPipKey: EnvironmentKey {
    static let defaultValue: AskPipAction? = nil
}

private struct PipLookKey: EnvironmentKey {
    static let defaultValue = PipLook()
}

extension EnvironmentValues {
    var askPip: AskPipAction? {
        get { self[AskPipKey.self] }
        set { self[AskPipKey.self] = newValue }
    }

    var pipLook: PipLook {
        get { self[PipLookKey.self] }
        set { self[PipLookKey.self] = newValue }
    }
}

/// What Pip daydreams about. What Pip says lives with each character (PipPersonality.swift).
enum PipLines {
    /// Daydreams are words only; emoji bubbles covered Pip's face (#106).
    static let foods = ["Strawberries…", "Avocado toast…", "Warm bread…", "Crunchy carrots…", "Cheese…",
                        "Rice balls…", "Bananas…", "Broccoli trees…", "Noodle soup…", "Blueberries…",
                        "Eggs and toast…", "Mangoes…", "Pizza night…", "Apples…"]
}

/// A speech bubble (tap) or a thinking bubble (daydream) above Pip.
struct PipBubble: View {
    enum Content: Equatable { case say(String), think(String) }

    let content: Content
    let pipSize: CGFloat
    @State private var shift: CGFloat = 0

    var body: some View {
        bubble.keepOnScreen($shift)
    }

    @ViewBuilder private var bubble: some View {
        switch content {
        case .say(let line):
            Text(line)
                .font(.system(size: max(13, min(17, pipSize * 0.22)), weight: .bold, design: .rounded))
                .foregroundStyle(Palette.ink)
                .lineLimit(1)
                .fixedSize()
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(
                    Capsule().fill(Palette.surface)
                        .shadow(color: .black.opacity(0.12), radius: 4, y: 2)
                )
                .overlay(alignment: .bottom) {
                    // The tail keeps pointing at Pip when the bubble is nudged sideways.
                    Triangle().fill(Palette.surface)
                        .frame(width: 12, height: 7)
                        .offset(x: max(-40, min(40, -shift)), y: 6)
                }
                .accessibilityHidden(true)
        case .think(let thought):
            VStack(spacing: 2) {
                Text(thought)
                    .font(.system(size: max(13, min(16, pipSize * 0.2)), weight: .semibold, design: .rounded))
                    .italic()
                    .foregroundStyle(Palette.ink2)
                    .lineLimit(1)
                    .fixedSize()
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(Capsule().fill(Palette.surface).shadow(color: .black.opacity(0.12), radius: 4, y: 2))
                Circle().fill(Palette.surface).frame(width: 9, height: 9).offset(x: -10 - shift * 0.6)
                Circle().fill(Palette.surface).frame(width: 5, height: 5).offset(x: -16 - shift)
            }
            .accessibilityHidden(true)
        }
    }
}

private struct Triangle: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.minX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        p.closeSubpath()
        return p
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
                let width = mood == .content ? 0.26 : 0.16
                smile.move(to: CGPoint(x: c.x - width * r, y: c.y + 0.16 * r))
                smile.addQuadCurve(to: CGPoint(x: c.x + width * r, y: c.y + 0.16 * r),
                                   control: CGPoint(x: c.x, y: c.y + (mood == .content ? 0.46 : 0.3) * r))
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
