import SwiftUI

/// Portion Size's 12 tutorial videos plus the app tutorial. Videos open in YouTube, the only online part of Nouri.
struct LearnView: View {
    struct Video: Identifiable {
        let id: Int
        let title: String
        let youtubeID: String
        let shape: SoftShape.Kind
        let color: Color
        var url: URL { URL(string: "https://youtu.be/\(youtubeID)")! }
    }

    static let videos: [Video] = [
        Video(id: 1, title: "MyPlate Vegetables", youtubeID: "dv4DjF388bs", shape: .clover, color: FoodGroup.vegetables.swatch.fill),
        Video(id: 2, title: "MyPlate Protein", youtubeID: "JGD_LzXACjU", shape: .pebble, color: FoodGroup.protein.swatch.fill),
        Video(id: 3, title: "MyPlate Overview", youtubeID: "kP9kYMbRXWw", shape: .puff, color: Palette.butter),
        Video(id: 4, title: "MyPlate Grains", youtubeID: "lRqKqeOGo-M", shape: .sunny, color: FoodGroup.grains.swatch.fill),
        Video(id: 5, title: "MyPlate Fruits", youtubeID: "9s8PpEq-orE", shape: .blossom, color: FoodGroup.fruit.swatch.fill),
        Video(id: 6, title: "Med Diet Overview", youtubeID: "ESSzLcajE0Q", shape: .sun, color: Color(hex: 0x89B7C2)),
        Video(id: 7, title: "MyPlate Dairy", youtubeID: "jYIstRLk_Ks", shape: .drop, color: FoodGroup.dairy.swatch.fill),
        Video(id: 8, title: "Low Sugar Fruits", youtubeID: "LNNyGtLi2a4", shape: .blossomSmall, color: Color(hex: 0xF296BD)),
        Video(id: 9, title: "Low Sodium", youtubeID: "I0HJPl_iDG0", shape: .twinkle, color: Color(hex: 0xC6D6F8)),
        Video(id: 10, title: "Non Starchy Veggies", youtubeID: "Blkn5AXUVVs", shape: .clover, color: Color(hex: 0xC9D8B5)),
        Video(id: 11, title: "SMART Goals", youtubeID: "BPQbZ-hGXZ4", shape: .sunSmall, color: FoodGroup.other.swatch.fill),
        Video(id: 12, title: "Reading Labels", youtubeID: "vUHSeDfu0oE", shape: .arch, color: Color(hex: 0xE9E1F3))
    ]

    @State private var showTutorial = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.m) {
                Button { showTutorial = true } label: {
                    HStack(spacing: Spacing.m) {
                        PipView(mood: .delighted, size: 52)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("How Nouri works").font(Typo.headline).foregroundStyle(Palette.ink)
                            Text("A step-by-step tutorial").font(Typo.callout).foregroundStyle(Palette.ink2)
                        }
                        Spacer()
                        Image(systemName: "chevron.right").foregroundStyle(Palette.ink2)
                    }
                    .padding(Spacing.m)
                    .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Palette.butter.opacity(0.5)))
                }
                .buttonStyle(PressDownStyle())

                SectionLabel(text: "Videos · open in YouTube")
                LazyVGrid(columns: [GridItem(.flexible(), spacing: Spacing.m), GridItem(.flexible(), spacing: Spacing.m)], spacing: Spacing.m) {
                    ForEach(Self.videos) { video in
                        Link(destination: video.url) {
                            VStack(alignment: .leading, spacing: Spacing.s) {
                                ZStack {
                                    RoundedRectangle(cornerRadius: 18, style: .continuous).fill(video.color.opacity(0.45))
                                    SoftShape(kind: video.shape, seed: video.id.shapeSeed).fill(video.color)
                                        .frame(width: 54, height: 54)
                                    Image(systemName: "play.fill")
                                        .font(.system(size: 16, weight: .bold))
                                        .foregroundStyle(Palette.ink)
                                }
                                .frame(height: 96)
                                Text(video.title).font(Typo.callout.weight(.semibold)).foregroundStyle(Palette.ink)
                                    .multilineTextAlignment(.leading)
                                    .lineLimit(2, reservesSpace: true)
                            }
                        }
                        .simultaneousGesture(TapGesture().onEnded { UsageLog.shared.tap("video:\(video.title)") })
                        .accessibilityLabel("\(video.title) video")
                        .accessibilityHint("Opens in YouTube")
                    }
                }
            }
            .padding(Spacing.screen)
            .padding(.bottom, 100)
        }
        .background(Palette.canvas)
        .navigationTitle("Learn")
        .fullScreenCover(isPresented: $showTutorial) { TutorialView() }
    }
}

/// A short walk through the app: three slides. Shown on first launch and from Learn.
struct TutorialView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(ProfileStore.self) private var store
    @State private var page = 0

    private struct Step {
        let title: String
        let text: String
        let shapes: [SoftShape.Kind]
        let colors: [Color]
    }

    private let steps: [Step] = [
        Step(title: "Every food is a shape",
             text: "Log what you eat and today’s plate fills up. I’m Pip. I’ll keep you company.",
             shapes: [], colors: []),
        Step(title: "Snap, search or describe",
             text: "Take one photo and tap each food in it, or just type “eggs, toast, coffee”.",
             shapes: [.blossom, .sunny, .drop, .clover],
             colors: [FoodGroup.fruit.swatch.fill, FoodGroup.grains.swatch.fill, FoodGroup.dairy.swatch.fill, FoodGroup.vegetables.swatch.fill]),
        Step(title: "Look back when curious",
             text: "Diary keeps every plate. Insights shows the science. Add your details in Me for amounts that fit you.",
             shapes: [.puff, .pebble, .blossom],
             colors: [Color(hex: 0xD5C6E7), FoodGroup.vegetables.swatch.fill, Palette.blush])
    ]

    var body: some View {
        GeometryReader { geo in
            VStack(spacing: 0) {
                HStack {
                    Text("\(page + 1) of \(steps.count)")
                        .font(Typo.callout.weight(.semibold)).foregroundStyle(Palette.ink2)
                    Spacer()
                    Button("Skip") { finish() }
                        .font(Typo.headline).foregroundStyle(Palette.ink2)
                        .frame(minWidth: 44, minHeight: 44)
                }
                .padding(.horizontal, Spacing.screen)

                TabView(selection: $page) {
                    ForEach(steps.indices, id: \.self) { i in
                        VStack(alignment: .leading, spacing: Spacing.l) {
                            illustration(steps[i], side: min(geo.size.width - 40, geo.size.height * 0.42))
                                .frame(maxWidth: .infinity)
                            Text(steps[i].title)
                                .font(Typo.display(40, relativeTo: .largeTitle))
                                .foregroundStyle(Palette.ink)
                                .fixedSize(horizontal: false, vertical: true)
                            Text(steps[i].text)
                                .font(.system(.title2, design: .rounded).weight(.medium))
                                .foregroundStyle(Palette.ink2)
                                .fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, Spacing.screen)
                        .tag(i)
                        .accessibilityElement(children: .combine)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .never))

                HStack(spacing: 8) {
                    ForEach(steps.indices, id: \.self) { i in
                        Capsule().fill(i == page ? Palette.ink : Palette.rim)
                            .frame(width: i == page ? 28 : 10, height: 10)
                    }
                }
                .animation(Motion.snappy, value: page)
                .padding(.bottom, Spacing.m)
                .accessibilityHidden(true)

                Button {
                    if page < steps.count - 1 {
                        withAnimation(Motion.snappy) { page += 1 }
                    } else {
                        finish()
                    }
                } label: {
                    Text(page < steps.count - 1 ? "Next" : "Let’s eat")
                        .font(Typo.title2)
                        .frame(maxWidth: .infinity, minHeight: 60)
                }
                .buttonStyle(SlabButtonStyle())
                .padding(.horizontal, Spacing.screen)
                .padding(.bottom, Spacing.s)
            }
        }
        .background(Palette.canvas.ignoresSafeArea())
    }

    @ViewBuilder
    private func illustration(_ step: Step, side: CGFloat) -> some View {
        if step.shapes.isEmpty {
            ZStack {
                Circle().fill(Palette.plate).frame(width: side, height: side)
                Circle().stroke(Palette.rim, lineWidth: 4).frame(width: side * 0.84, height: side * 0.84)
                PipView(mood: .delighted, size: side * 0.5)
            }
            .frame(width: side, height: side)
        } else {
            ZStack {
                Circle().fill(Palette.plate).frame(width: side, height: side)
                Circle().stroke(Palette.rim, lineWidth: 4).frame(width: side * 0.84, height: side * 0.84)
                ForEach(step.shapes.indices, id: \.self) { i in
                    let count = step.shapes.count
                    let angle = Double(i) / Double(count) * 2 * .pi - .pi / 2
                    let distance = side * 0.2
                    SoftShape(kind: step.shapes[i], seed: UInt64(i + 1))
                        .fill(step.colors[i % max(1, step.colors.count)])
                        .frame(width: side * 0.3, height: side * 0.3)
                        .offset(x: cos(angle) * distance, y: sin(angle) * distance)
                }
            }
            .frame(width: side, height: side)
        }
    }

    private func finish() {
        store.hasSeenTutorial = true
        dismiss()
    }
}
