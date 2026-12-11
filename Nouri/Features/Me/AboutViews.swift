import SwiftUI

/// Who made Nouri, what it costs (nothing), and where the numbers come from (#116).
struct AboutNouriView: View {
    static let developerURL = URL(string: "https://nouri.cyclebyte.dev/about")!
    static let sourceURL = URL(string: "https://github.com/ba5eem/nouri")!

    private var version: String {
        let info = Bundle.main.infoDictionary
        let short = info?["CFBundleShortVersionString"] as? String ?? "?"
        let build = info?["CFBundleVersion"] as? String ?? "?"
        return "\(short) (\(build))"
    }

    var body: some View {
        List {
            Section {
                VStack(spacing: Spacing.s) {
                    PipView(mood: .delighted, size: 72, daydreams: false)
                    Text("Nouri").font(Typo.title).foregroundStyle(Palette.ink)
                    Text("Celebrate food. Fill your plate with color.")
                        .font(Typo.callout).foregroundStyle(Palette.ink2)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, Spacing.s)
                .listRowBackground(Color.clear)
            }

            Section("The promise") {
                promise("gift", "Free", "No price, no subscription, no in-app purchases.")
                promise("nosign", "No ads", "Nothing in Nouri is for sale, and nobody pays to be shown to you.")
                promise("eye.slash", "No tracking", "No accounts, no analytics, no data sent anywhere. Your diary stays on this iPhone.")
                promise("chevron.left.forwardslash.chevron.right", "Open source", "The code is public under the MIT license.")
            }

            Section {
                Text("Nouri was designed and built by Baseem at Cyclebyte LLC, as an independent project to show what thoughtful software engineering and design can look like.")
                    .font(Typo.body).foregroundStyle(Palette.ink)
                Text("If you like this app, I’d love to hear from you, and I can build something for you too.")
                    .font(Typo.body).foregroundStyle(Palette.ink)
                Link(destination: Self.developerURL) {
                    Label("Meet the developer", systemImage: "person.crop.circle")
                }
                Link(destination: Self.sourceURL) {
                    Label("Source code on GitHub", systemImage: "chevron.left.forwardslash.chevron.right")
                }
            } header: {
                Text("Who made this")
            } footer: {
                Text("Links open in Safari. That’s the only time Nouri goes online, apart from Learn videos you choose to play.")
            }

            Section("Where the numbers come from") {
                credit("Food data", "USDA Food and Nutrient Database for Dietary Studies (FNDDS), public domain")
                credit("Daily amounts", "Dietary Guidelines for Americans 2025–2030; Mediterranean and Vegetarian patterns from the 2020–2025 edition")
                credit("DASH", "NIH National Heart, Lung, and Blood Institute")
                credit("Energy estimate", "National Academies, Dietary Reference Intakes for Energy (2023)")
                credit("Font", "Bricolage Grotesque, SIL Open Font License 1.1")
            }

            Section {
                NavigationLink("Privacy") { PrivacyView() }
                NavigationLink(HealthDisclaimer.title) { DisclaimerView() }
                LabeledContent("Version", value: version)
                LabeledContent("License", value: "MIT")
            } footer: {
                Text("© 2026 Cyclebyte LLC")
            }
        }
        .scrollContentBackground(.hidden)
        .background(Palette.canvas)
        .navigationTitle("About Nouri")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func promise(_ icon: String, _ title: String, _ detail: String) -> some View {
        HStack(alignment: .top, spacing: Spacing.m) {
            Image(systemName: icon)
                .font(.body.weight(.semibold))
                .foregroundStyle(Palette.ink)
                .frame(width: 28)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(Typo.headline).foregroundStyle(Palette.ink)
                Text(detail).font(Typo.callout).foregroundStyle(Palette.ink2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func credit(_ title: String, _ source: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(Typo.callout.weight(.semibold)).foregroundStyle(Palette.ink)
            Text(source).font(Typo.caption).foregroundStyle(Palette.ink2)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }
}

/// Plain-language privacy policy (#116). Matches PrivacyInfo.xcprivacy: no tracking, no data collected.
struct PrivacyView: View {
    static let effectiveDate = "December 11, 2026"

    static let sections: [(String, String)] = [
        ("The short version",
         "Nouri doesn’t collect, sell or share your data. There’s no account, no sign-in, no ads, no analytics and no tracking. Everything you log stays on your iPhone."),
        ("What stays on your iPhone",
         "Your meals, foods, notes, meal photos, water, favorites, My foods, profile (age, sex, height, weight, activity and plan) and settings are stored only on this device. Nouri’s usage log, which you can see in Me, is kept on the device too and is never sent anywhere."),
        ("Camera and photos",
         "Nouri asks for the camera or your photo library only when you choose to add a meal photo. Photos are kept inside Nouri on this iPhone. You can remove old photos in Me at any time."),
        ("Reminders",
         "Meal and water reminders are local notifications scheduled on your iPhone. No server is involved."),
        ("Exports and backups",
         "A PDF or backup file is made only when you ask, and goes only where you send it with the share sheet. Once you share it, it’s handled by whatever app or person you gave it to. Temporary export files are cleared the next time Nouri opens."),
        ("Going online",
         "Nouri works offline. It opens the internet only when you tap something that says so: a Learn video (which plays on YouTube, under Google’s privacy policy) or a link in About (which opens in Safari)."),
        ("Health data",
         "Nouri doesn’t read from or write to Apple Health."),
        ("Deleting your data",
         "Me → Erase everything removes all meals, water, favorites, My foods and your profile from Nouri. Deleting the app also removes everything it stored."),
        ("Children",
         "Nouri is intended for adults aged 18 and older and isn’t directed to children."),
        ("Changes",
         "If this policy changes, the new version will ship with an app update and show a new effective date here."),
        ("Contact",
         "Questions about privacy: nouri.cyclebyte.dev/about")
    ]

    var body: some View {
        List {
            ForEach(Self.sections, id: \.0) { title, body in
                Section(title) {
                    Text(body).font(Typo.callout).foregroundStyle(Palette.ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Section {
                Text("Effective \(Self.effectiveDate). Cyclebyte LLC.")
                    .font(Typo.caption).foregroundStyle(Palette.ink2)
            }
        }
        .scrollContentBackground(.hidden)
        .background(Palette.canvas)
        .navigationTitle("Privacy")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct DisclaimerView: View {
    var body: some View {
        List {
            Section {
                ForEach(HealthDisclaimer.paragraphs, id: \.self) { paragraph in
                    Text(paragraph).font(Typo.callout).foregroundStyle(Palette.ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(Palette.canvas)
        .navigationTitle(HealthDisclaimer.title)
        .navigationBarTitleDisplayMode(.inline)
    }
}
