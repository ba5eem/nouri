import Foundation
import Observation

/// The person's profile, kept on the phone in UserDefaults.
@MainActor
@Observable
final class ProfileStore {
    private static let key = "nouri.profile.v1"
    private let defaults: UserDefaults

    var profile: Profile {
        didSet { save() }
    }

    var hasOnboarded: Bool {
        didSet { defaults.set(hasOnboarded, forKey: "nouri.onboarded") }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: Self.key),
           let stored = try? JSONDecoder().decode(Profile.self, from: data) {
            profile = stored
        } else {
            profile = Profile()
        }
        hasOnboarded = defaults.bool(forKey: "nouri.onboarded")
    }

    var targets: PlateTargets { MyPlateCalculator.targets(for: profile) }

    private func save() {
        if let data = try? JSONEncoder().encode(profile) {
            defaults.set(data, forKey: Self.key)
        }
    }

    func reset() {
        profile = Profile()
        hasOnboarded = false
    }
}
