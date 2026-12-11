import SwiftUI
import SwiftData

/// Long-press Pip to ask about today (#76). Answers come from today's meals, on the phone.
struct AskPipSheet: View {
    @Environment(ProfileStore.self) private var profileStore
    @Environment(\.pipLook) private var look
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \MealEntry.loggedAt) private var entries: [MealEntry]

    @State private var answer: AskPip.Answer?
    @State private var cheer = 0
    /// Counts questions asked, so asking again gets a fresh opener (#110).
    @State private var asked = 0

    private var todayKey: Int { CivilDay.key(for: .now) }
    /// The same view of today that Insights uses (#85, #87).
    private var today: DayEvidence { DayEvidence(dayKey: todayKey, entries: entries) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: Spacing.l) {
                    PipView(mood: answer?.tone == .plenty ? .delighted : .content, size: 72, cheer: cheer, daydreams: false)
                        .padding(.top, Spacing.m)
                    answerCard
                    questions
                }
                .padding(Spacing.screen)
                .padding(.bottom, Spacing.xl)
            }
            .background(Palette.canvas)
            .navigationTitle("Ask \(look.character.label)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
        .environment(\.askPip, nil)
    }

    @ViewBuilder private var answerCard: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            Text(answer?.text ?? "Hi! Ask me about today’s plate.")
                .font(Typo.headline)
                .foregroundStyle(Palette.ink)
                .fixedSize(horizontal: false, vertical: true)
            if let detail = answer?.detail, !detail.isEmpty {
                Text(detail).font(Typo.caption).foregroundStyle(Palette.ink2)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Spacing.m)
        .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Palette.surface))
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.updatesFrequently)
    }

    private var questions: some View {
        VStack(spacing: Spacing.s) {
            ForEach(AskPip.Question.allCases) { question in
                Button { ask(question) } label: {
                    Text(question.text).frame(maxWidth: .infinity, alignment: .leading)
                }
                .buttonStyle(ChipStyle(selected: false))
            }
        }
    }

    private func ask(_ question: AskPip.Question) {
        let result = AskPip.answer(question, day: today, targets: profileStore.targets,
                                   character: look.character, seed: todayKey + (AskPip.Question.allCases.firstIndex(of: question) ?? 0) + asked)
        asked += 1
        Haptics.tick()
        withAnimation(Motion.bouncy) { answer = result }
        if result.tone == .plenty { cheer += 1 }
        AccessibilityNotification.Announcement("Pip says: " + result.text).post()
    }
}
