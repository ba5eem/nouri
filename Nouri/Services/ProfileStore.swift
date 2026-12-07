import Foundation
import Observation
import CryptoKit

/// The person's profile and app settings, kept on the phone in UserDefaults.
@MainActor
@Observable
final class ProfileStore {
    private static let key = "nouri.profile.v1"
    private static let lockKey = "nouri.settingsLock.sha256"
    private static let tutorialKey = "nouri.tutorialSeen"
    private let defaults: UserDefaults

    var profile: Profile {
        didSet { save() }
    }

    var hasSeenTutorial: Bool {
        didSet { defaults.set(hasSeenTutorial, forKey: Self.tutorialKey) }
    }

    /// Settings password (stored as a SHA-256 hash). Unlocked state lasts until the app closes.
    private(set) var lockHash: String?
    var isUnlocked = false

    var isLocked: Bool { lockHash != nil && !isUnlocked }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: Self.key),
           let stored = try? JSONDecoder().decode(Profile.self, from: data) {
            profile = stored
        } else {
            profile = Profile()
        }
        hasSeenTutorial = defaults.bool(forKey: Self.tutorialKey)
        lockHash = defaults.string(forKey: Self.lockKey)
    }

    var targets: PlateTargets { MyPlateCalculator.targets(for: profile) }

    private func save() {
        if let data = try? JSONEncoder().encode(profile) {
            defaults.set(data, forKey: Self.key)
        }
    }

    private static func hash(_ password: String) -> String {
        SHA256.hash(data: Data(password.utf8)).map { String(format: "%02x", $0) }.joined()
    }

    func setPassword(_ password: String) {
        let h = Self.hash(password)
        lockHash = h
        isUnlocked = true
        defaults.set(h, forKey: Self.lockKey)
    }

    func removePassword() {
        lockHash = nil
        isUnlocked = false
        defaults.removeObject(forKey: Self.lockKey)
    }

    @discardableResult
    func unlock(_ password: String) -> Bool {
        isUnlocked = Self.hash(password) == lockHash
        return isUnlocked
    }

    func reset() {
        profile = Profile()
        removePassword()
    }
}
