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
                                    SoftShape(kind: video.shape, seed: UInt64(video.id)).fill(video.color)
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

/// A step-by-step walk through the app. Shown on first launch and from Learn.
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
        Step(title: "Hello, I’m Pip", text: "Nouri celebrates what you eat. Every food you log becomes a soft shape on today’s plate.",
             shapes: [], colors: []),
        Step(title: "Six meals a day", text: "Breakfast, morning snack, lunch, afternoon snack, dinner and evening snack ring the plate. Tap one, or use the meal button above “Add”.",
             shapes: [.sun, .sunSmall, .arch, .blossomSmall, .crescent, .twinkle],
             colors: Meal.allCases.map(\.color)),
        Step(title: "Search or describe", text: "Type a food, or describe the whole meal: “eggs, toast, coffee”. Pick a portion and how many, or type the grams.",
             shapes: [.blossom, .sunny, .pebble], colors: [FoodGroup.fruit.swatch.fill, FoodGroup.grains.swatch.fill, FoodGroup.protein.swatch.fill]),
        Step(title: "One photo, many foods", text: "Snap your plate, then tap each food in the picture (banana, oatmeal, milk) and find it. Or save the photo alone with a description.",
             shapes: [.clover, .drop, .blossom], colors: [FoodGroup.vegetables.swatch.fill, FoodGroup.dairy.swatch.fill, FoodGroup.fruit.swatch.fill]),
        Step(title: "Again, skipped, leftovers", text: "Re-log a recent meal in one tap. Mark a meal “didn’t eat”. After eating, open the meal, photograph what’s left and slide to how much you ate.",
             shapes: [.puff, .crescent], colors: [Palette.butter, Color(hex: 0x99B7F5)]),
        Step(title: "Your diary", text: "Swipe through weeks of plates, see every logged day newest first, jump to any date, and export your history as a PDF from Me.",
             shapes: [.puff, .puff, .puff], colors: [Color(hex: 0xD5C6E7), Color(hex: 0xE9E1F3), Color(hex: 0xD5C6E7)]),
        Step(title: "For the curious", text: "Insights shows food groups against your daily amounts, energy, the saturated-fat and added-sugar limits, and trends. Tap a group to see what filled it.",
             shapes: [.pebble], colors: [FoodGroup.vegetables.swatch.fill]),
        Step(title: "Make it yours", text: "Add your details in Me for amounts that fit you. Set gentle reminders, and a settings password if you like.",
             shapes: [.blossom], colors: [Palette.blush])
    ]

    var body: some View {
        VStack(spacing: Spacing.l) {
            HStack {
                Spacer()
                Button("Skip") { finish() }.font(Typo.headline).foregroundStyle(Palette.ink2)
            }
            TabView(selection: $page) {
                ForEach(steps.indices, id: \.self) { i in
                    VStack(spacing: Spacing.l) {
                        illustration(steps[i])
                            .frame(height: 220)
                        Text(steps[i].title)
                            .font(Typo.title)
                            .foregroundStyle(Palette.ink)
                            .multilineTextAlignment(.center)
                        Text(steps[i].text)
                            .font(Typo.body)
                            .foregroundStyle(Palette.ink2)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, Spacing.l)
                        Spacer()
                    }
                    .tag(i)
                    .accessibilityElement(children: .combine)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .always))
            .indexViewStyle(.page(backgroundDisplayMode: .always))

            Button {
                if page < steps.count - 1 {
                    withAnimation(Motion.snappy) { page += 1 }
                } else {
                    finish()
                }
            } label: {
                Text(page < steps.count - 1 ? "Next" : "Let’s eat").frame(maxWidth: .infinity)
            }
            .buttonStyle(SlabButtonStyle())
        }
        .padding(Spacing.screen)
        .background(Palette.canvas.ignoresSafeArea())
    }

    @ViewBuilder
    private func illustration(_ step: Step) -> some View {
        if step.shapes.isEmpty {
            PipView(mood: .delighted, size: 140)
        } else {
            ZStack {
                Circle().fill(Palette.plate).frame(width: 210, height: 210)
                Circle().stroke(Palette.rim, lineWidth: 3).frame(width: 180, height: 180)
                ForEach(step.shapes.indices, id: \.self) { i in
                    let count = step.shapes.count
                    let angle = Double(i) / Double(count) * 2 * .pi - .pi / 2
                    let distance: CGFloat = count == 1 ? 0 : (count > 3 ? 64 : 40)
                    SoftShape(kind: step.shapes[i], seed: UInt64(i + 1))
                        .fill(step.colors[i % max(1, step.colors.count)])
                        .frame(width: count > 3 ? 40 : 70, height: count > 3 ? 40 : 70)
                        .offset(x: cos(angle) * distance, y: sin(angle) * distance)
                }
            }
        }
    }

    private func finish() {
        store.hasSeenTutorial = true
        dismiss()
    }
}
