import SwiftUI
import SwiftData

/// "I had water": one tap, no numbers. Long press to say how much, or take a splash back.
/// The drop grows a little with each splash. Once there's been enough water for the day it pops and
/// leaves a small wave (issue #54), and Nouri says the day's water is met (#108). Never shown as a number.
struct WaterButton: View {
    @Environment(\.modelContext) private var context
    @Environment(ProfileStore.self) private var profileStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Query(sort: \WaterSip.at) private var allSips: [WaterSip]
    var day: Date = .now

    @State private var splashes = 0
    @State private var bursts = 0
    @State private var cheer: String?
    @State private var cheerShift: CGFloat = 0
    @State private var cheerTask: Task<Void, Never>?

    private var dayKey: Int { CivilDay.key(for: day) }
    private var todays: [WaterSip] { WaterLog.sips(on: dayKey, in: allSips) }
    private var progress: Double { WaterLog.progress(todays, enough: WaterLog.enough(for: profileStore.profile)) }
    private var watered: Bool { progress >= 1 }

    var body: some View {
        VStack(spacing: 4) {
            drop
            droplets
        }
        .overlay(alignment: .top) {
            if let cheer {
                Text(cheer)
                    .font(Typo.caption.weight(.bold))
                    .foregroundStyle(Palette.ink)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 200)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 10).padding(.vertical, 5)
                    .background(Capsule().fill(Palette.surface).shadow(color: .black.opacity(0.1), radius: 3, y: 1))
                    .keepOnScreen($cheerShift)
                    .alignmentGuide(.top) { $0[.bottom] + 2 }
                    .transition(.opacity.combined(with: .scale(scale: 0.6, anchor: .bottom)))
                    .accessibilityHidden(true)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture { splash(nil) }
        .contextMenu { menu }
        .accessibilityElement()
        .accessibilityLabel("Water")
        .accessibilityValue(watered ? "All watered today" : (todays.isEmpty ? "None noted yet" : "\(todays.count) noted today"))
        .accessibilityHint("Double-tap if you had water. Use actions to say how much.")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { splash(nil) }
        .accessibilityActions {
            ForEach(WaterAmount.allCases) { amount in
                Button(amount.label(units: profileStore.profile.units)) { splash(amount) }
            }
            if !todays.isEmpty { Button("Take one back") { takeBack() } }
        }
    }

    private var drop: some View {
        ZStack {
            ForEach(0..<2, id: \.self) { ring in
                Circle()
                    .stroke(Color(hex: 0x7FC4EC).opacity(0.6), lineWidth: 2)
                    .keyframeAnimator(initialValue: Ripple(), trigger: splashes) { view, r in
                        view.scaleEffect(r.scale).opacity(r.opacity)
                    } keyframes: { _ in
                        KeyframeTrack(\.scale) {
                            LinearKeyframe(0.6, duration: 0.01)
                            CubicKeyframe(1.0, duration: 0.01 + Double(ring) * 0.12)
                            CubicKeyframe(1.6, duration: 0.6)
                        }
                        KeyframeTrack(\.opacity) {
                            LinearKeyframe(splashes == 0 || reduceMotion ? 0 : 1, duration: 0.01 + Double(ring) * 0.12)
                            CubicKeyframe(0, duration: 0.6)
                        }
                    }
            }
            if watered {
                Image(systemName: "water.waves")
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(Color(hex: 0x6CB8E6).opacity(0.7))
                    .transition(.scale(scale: 0.3).combined(with: .opacity))
            } else {
                bigDrop
                    .scaleEffect(0.72 + 0.5 * progress, anchor: .bottom)
                    .transition(.asymmetric(insertion: .scale(scale: 0.3).combined(with: .opacity),
                                            removal: .scale(scale: reduceMotion ? 1 : 1.8).combined(with: .opacity)))
            }
            burst
        }
        .animation(reduceMotion ? nil : Motion.bouncy, value: progress)
        .frame(width: 56, height: 56)
    }

    private var bigDrop: some View {
        SoftShape(kind: .drop)
            .fill(LinearGradient(colors: [Color(hex: 0xBFE4FA), Color(hex: 0x6CB8E6)], startPoint: .top, endPoint: .bottom))
            .frame(width: 34, height: 42)
            .overlay(
                Ellipse().fill(Color.white.opacity(0.7))
                    .frame(width: 7, height: 11)
                    .rotationEffect(.degrees(-25))
                    .offset(x: -7, y: 3)
            )
            .keyframeAnimator(initialValue: 1.0, trigger: splashes) { view, s in
                view.scaleEffect(x: 2 - s, y: s, anchor: .bottom)
            } keyframes: { _ in
                CubicKeyframe(reduceMotion ? 1 : 0.8, duration: 0.08)
                SpringKeyframe(1, duration: 0.5, spring: .bouncy)
            }
    }

    /// Little drops that fly out when the big drop pops.
    private var burst: some View {
        ZStack {
            ForEach(0..<8, id: \.self) { i in
                let angle = Double(i) / 8 * 2 * .pi
                SoftShape(kind: .drop)
                    .fill(Color(hex: 0x6CB8E6))
                    .frame(width: 8, height: 10)
                    .keyframeAnimator(initialValue: Burst(), trigger: bursts) { view, b in
                        view.offset(x: cos(angle) * b.distance, y: sin(angle) * b.distance).opacity(b.opacity)
                    } keyframes: { _ in
                        KeyframeTrack(\.distance) {
                            LinearKeyframe(0, duration: 0.01)
                            CubicKeyframe(34, duration: 0.5)
                        }
                        KeyframeTrack(\.opacity) {
                            LinearKeyframe(bursts == 0 || reduceMotion ? 0 : 1, duration: 0.01)
                            CubicKeyframe(0, duration: 0.5)
                        }
                    }
            }
        }
        .allowsHitTesting(false)
    }

    /// A little droplet for each splash today, without a total.
    private var droplets: some View {
        HStack(spacing: 2) {
            if todays.isEmpty {
                Text("Water").font(Typo.caption).foregroundStyle(Palette.ink2)
            } else {
                ForEach(todays.suffix(6)) { sip in
                    SoftShape(kind: .drop)
                        .fill(Color(hex: 0x6CB8E6))
                        .frame(width: sip.milliliters >= 500 ? 9 : 7, height: sip.milliliters >= 500 ? 11 : 9)
                        .transition(.scale.combined(with: .opacity))
                }
                if todays.count > 6 {
                    Text("+").font(Typo.caption.weight(.bold)).foregroundStyle(Color(hex: 0x3E8FC2))
                }
            }
        }
        .frame(height: 14)
    }

    @ViewBuilder private var menu: some View {
        Section("How much? (only if you like)") {
            ForEach(WaterAmount.allCases) { amount in
                Button { splash(amount) } label: {
                    Label(amount.label(units: profileStore.profile.units), systemImage: amount.symbol)
                }
            }
        }
        if !todays.isEmpty {
            Button(role: .destructive) { takeBack() } label: {
                Label("Take one back", systemImage: "arrow.uturn.backward")
            }
        }
    }

    private func splash(_ amount: WaterAmount?) {
        let wasWatered = watered
        guard WaterLog.add(amount, at: when, context: context) != nil else { return }
        splashes += 1
        let justWatered = !wasWatered && watered
        if justWatered {
            Haptics.success()
            bursts += 1
        } else {
            Haptics.drop(amount: 0.6)
        }
        let line = (justWatered ? WaterLog.wateredCheers.randomElement() : WaterLog.cheers.randomElement()) ?? "Splash!"
        AccessibilityNotification.Announcement(line).post()
        cheerTask?.cancel()
        withAnimation(reduceMotion ? .easeOut(duration: 0.15) : Motion.bouncy) { cheer = line }
        cheerTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(justWatered ? 4 : 1.6))
            guard !Task.isCancelled else { return }
            withAnimation(Motion.gentle) { cheer = nil }
        }
    }

    private func takeBack() {
        if WaterLog.removeLast(on: dayKey, from: allSips, context: context) { Haptics.tick() }
    }

    /// Now for today; midday for another day, so it lands on that date.
    private var when: Date {
        CivilDay.key(for: .now) == dayKey ? .now
            : (Calendar.current.date(bySettingHour: 12, minute: 0, second: 0, of: day) ?? day)
    }

    private struct Ripple { var scale = 0.6, opacity = 0.0 }
    private struct Burst { var distance = 0.0, opacity = 0.0 }
}
