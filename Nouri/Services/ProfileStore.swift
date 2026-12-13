import Foundation
import Observation
import CryptoKit

/// The person's profile and app settings, kept on the phone in UserDefaults.
@MainActor
@Observable
final class ProfileStore {
    private static let key = "nouri.profile.v1"
    /// Older versions kept an unsalted SHA-256 here; it is replaced by the Keychain verifier on the next unlock.
    private static let legacyLockKey = "nouri.settingsLock.sha256"
    private static let tutorialKey = "nouri.tutorialSeen"
    /// Wrong guesses and the wait, kept across launches so quitting Nouri doesn't reset them (#144).
    private static let attemptsKey = "nouri.settingsLock.failedAttempts"
    private static let retryKey = "nouri.settingsLock.retryAfter"
    /// Whether a password was set, not the password. A Keychain that can't be read keeps settings locked only
    /// when this says one exists, so a Keychain error never locks someone out of settings they never locked (#145).
    private static let isSetKey = "nouri.settingsLock.isSet"
    private let defaults: UserDefaults

    var profile: Profile {
        didSet { save() }
    }

    var hasSeenTutorial: Bool {
        didSet { defaults.set(hasSeenTutorial, forKey: Self.tutorialKey) }
    }

    /// Settings password: a PBKDF2 verifier in the Keychain (#30). Unlocked state lasts until the app closes.
    private let vault: PasswordVault
    private(set) var hasPassword = false
    var isUnlocked = false
    /// Wrong attempts in a row, and when the next attempt is allowed.
    private(set) var failedAttempts = 0 {
        didSet { defaults.set(failedAttempts, forKey: Self.attemptsKey) }
    }
    private(set) var retryAfter: Date? {
        didSet { defaults.set(retryAfter, forKey: Self.retryKey) }
    }

    var isLocked: Bool { hasPassword && !isUnlocked }

    init(defaults: UserDefaults = .standard, vault: PasswordVault = PasswordVault()) {
        self.defaults = defaults
        self.vault = vault
        if let data = defaults.data(forKey: Self.key),
           let stored = try? JSONDecoder().decode(Profile.self, from: data) {
            profile = stored
        } else {
            profile = Profile()
        }
        hasSeenTutorial = defaults.bool(forKey: Self.tutorialKey)
        failedAttempts = defaults.integer(forKey: Self.attemptsKey)
        retryAfter = defaults.object(forKey: Self.retryKey) as? Date
        refreshPasswordState()
    }

    /// Reads the Keychain again, for when it couldn't be read at launch (#145). Called when the app becomes active.
    /// It never unlocks: a password found later locks the settings; one confirmed absent lifts a lock that only
    /// an unreadable Keychain had set.
    func refreshPasswordState() {
        let legacy = defaults.string(forKey: Self.legacyLockKey) != nil
        switch vault.presence {
        case .present:
            defaults.set(true, forKey: Self.isSetKey)  // also marks passwords set before this flag existed
            hasPassword = true
        case .absent:
            defaults.removeObject(forKey: Self.isSetKey)
            hasPassword = legacy
        case .unavailable:
            hasPassword = legacy || defaults.bool(forKey: Self.isSetKey)
        }
    }

    var targets: PlateTargets { MyPlateCalculator.targets(for: profile) }

    private func save() {
        if let data = try? JSONEncoder().encode(profile) {
            defaults.set(data, forKey: Self.key)
        }
    }

    private static func legacyHash(_ password: String) -> String {
        SHA256.hash(data: Data(password.utf8)).map { String(format: "%02x", $0) }.joined()
    }

    @discardableResult
    func setPassword(_ password: String) -> Bool {
        guard vault.set(password) else { return false }
        defaults.removeObject(forKey: Self.legacyLockKey)
        defaults.set(true, forKey: Self.isSetKey)
        hasPassword = true
        isUnlocked = true
        failedAttempts = 0
        retryAfter = nil
        return true
    }

    func removePassword() {
        vault.remove()
        defaults.removeObject(forKey: Self.legacyLockKey)
        defaults.removeObject(forKey: Self.isSetKey)
        hasPassword = false
        isUnlocked = false
        failedAttempts = 0
        retryAfter = nil
    }

    enum UnlockResult: Equatable { case unlocked, wrong, waitUntil(Date) }

    /// After 5 wrong tries, each further try waits longer: 30 s, 1 min, 2 min … up to 15 min.
    func attemptUnlock(_ password: String, now: Date = .now) -> UnlockResult {
        // A clock set back can't stretch the wait past its longest step.
        if let until = retryAfter, until > now.addingTimeInterval(900) { retryAfter = now.addingTimeInterval(900) }
        if let until = retryAfter, until > now { return .waitUntil(until) }
        var ok = vault.verify(password)
        if !ok, let legacy = defaults.string(forKey: Self.legacyLockKey), Self.legacyHash(password) == legacy {
            ok = true
            if vault.set(password) { defaults.removeObject(forKey: Self.legacyLockKey) }  // upgrade once
        }
        if ok {
            isUnlocked = true
            failedAttempts = 0
            retryAfter = nil
            return .unlocked
        }
        failedAttempts += 1
        if failedAttempts >= 5 {
            let wait = min(900, 30 * pow(2, Double(failedAttempts - 5)))
            retryAfter = now.addingTimeInterval(wait)
        }
        return .wrong
    }

    @discardableResult
    func unlock(_ password: String) -> Bool { attemptUnlock(password) == .unlocked }

    func reset() {
        profile = Profile()
        removePassword()
    }
}
