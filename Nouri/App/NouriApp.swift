import SwiftUI
import SwiftData
import Observation

@main
struct NouriApp: App {
    @State private var database = FoodDatabase()
    @State private var profileStore = UITestMode.makeProfileStore()
    @State private var store = DataStore()
    @Environment(\.scenePhase) private var scenePhase

    init() {
        Fonts.register()
    }

    var body: some Scene {
        WindowGroup {
            Group {
                if let container = store.container {
                    RootView()
                        .modelContainer(container)
                        .task {
                            ExportFiles.removeAll()  // exports are for sharing right away, not keeping (#24)
                            await database.load()
                            UITestMode.seed(database: database, context: container.mainContext)
                            if profileStore.profile.autoRemoveOldPhotos {
                                PhotoCleanup.run(retentionDays: 28, context: container.mainContext)
                            }
                            DayMigration.run(context: container.mainContext)
                            SaturatedFatFix.runOnce(database: database, context: container.mainContext)
                        }
                        .onReceive(NotificationCenter.default.publisher(for: .NSSystemTimeZoneDidChange)) { _ in
                            NSTimeZone.resetSystemTimeZone()
                            DayMigration.run(context: container.mainContext)
                        }
                } else {
                    StoreProblemView(message: store.failure ?? "", retry: store.open)
                }
            }
            .environment(database)
            .environment(profileStore)
            .tint(Palette.ink)  // system controls in Nouri's ink, not green (issue #12)
            .preferredColorScheme(profileStore.profile.appearance.colorScheme)
            .environment(\.pipLook, PipLook(character: profileStore.profile.pipCharacter, color: profileStore.profile.pipColor,
                                            daydreams: profileStore.profile.pipDaydreams))
            .onChange(of: profileStore.profile.hapticsEnabled, initial: true) { _, on in Haptics.enabled = on }
        }
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .active:
                if store.container == nil { store.open() }
                profileStore.refreshPasswordState()  // the Keychain may not have been readable at launch (#145)
                UsageLog.shared.startSession()
                // Reshuffle the water jokes. The breaks repeat weekly on their own, so this is only for variety (#67).
                if profileStore.profile.waterReminders {
                    let profile = profileStore.profile
                    ReminderScheduler.refresh(for: profile)
                }
            case .background: UsageLog.shared.endSession()
            default: break
            }
        }
    }
}

/// Opens the meal store. A failure is shown with a retry instead of crashing, and the store on disk is never
/// deleted or replaced, so the diary is still there once the cause (full storage, a locked phone) is fixed (#37).
@MainActor
@Observable
final class DataStore {
    private(set) var container: ModelContainer?
    private(set) var failure: String?

    init() { open() }

    func open() {
        guard container == nil else { return }
        do {
            let opened = try UITestMode.makeContainer()
            container = opened
            failure = nil
            UsageLog.shared.configure(opened)
        } catch {
            failure = error.localizedDescription
        }
    }
}

/// Shown only if the meal store can't be opened.
struct StoreProblemView: View {
    let message: String
    var retry: () -> Void

    var body: some View {
        VStack(spacing: Spacing.l) {
            Spacer()
            PipView(mood: .content, size: 110)
            Text("Nouri can’t open your meals right now")
                .font(Typo.title).foregroundStyle(Palette.ink)
                .multilineTextAlignment(.center)
            Text("Your diary hasn’t been changed or deleted. This usually clears up after freeing some storage or restarting your iPhone. Then tap Try again.")
                .font(Typo.body).foregroundStyle(Palette.ink2)
                .multilineTextAlignment(.center)
            Button("Try again", action: retry)
                .buttonStyle(SlabButtonStyle())
            if !message.isEmpty {
                Text(message)
                    .font(Typo.caption).foregroundStyle(Palette.ink2)
                    .multilineTextAlignment(.center)
                    .textSelection(.enabled)
            }
            Spacer()
        }
        .padding(Spacing.xl)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Palette.canvas.ignoresSafeArea())
    }
}

extension Appearance {
    var colorScheme: ColorScheme? {
        switch self {
        case .light: return .light
        case .dark: return .dark
        case .system: return nil
        }
    }
}
