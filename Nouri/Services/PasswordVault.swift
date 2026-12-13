import Foundation
import Security
import CommonCrypto

/// Stores the settings-password verifier (#30): PBKDF2-SHA256 with a random salt, kept in the Keychain
/// (this device only, never in backups or UserDefaults). It gates Nouri's settings; it doesn't encrypt the diary.
struct PasswordVault {
    struct Verifier: Codable, Equatable {
        var salt: Data
        var hash: Data
        var rounds: UInt32
    }

    static let rounds: UInt32 = 210_000
    var storage: SecretStorage = KeychainStorage(account: "nouri.settingsPassword")

    /// Fails closed: a Keychain that can't be read right now (a locked phone, a launch before first unlock)
    /// counts as a password being set, never as none (#145).
    var hasPassword: Bool { storage.presence() != .absent }

    /// Whether a password is set, as far as the Keychain can say right now.
    var presence: SecretPresence { storage.presence() }

    func set(_ password: String) -> Bool {
        var salt = Data(count: 16)
        let ok = salt.withUnsafeMutableBytes { SecRandomCopyBytes(kSecRandomDefault, 16, $0.baseAddress!) } == errSecSuccess
        guard ok, let hash = Self.derive(password, salt: salt, rounds: Self.rounds),
              let data = try? JSONEncoder().encode(Verifier(salt: salt, hash: hash, rounds: Self.rounds)) else { return false }
        return storage.write(data)
    }

    func verify(_ password: String) -> Bool {
        guard let data = storage.read(), let v = try? JSONDecoder().decode(Verifier.self, from: data),
              let hash = Self.derive(password, salt: v.salt, rounds: v.rounds) else { return false }
        return Self.constantTimeEqual(hash, v.hash)
    }

    func remove() { storage.delete() }

    static func derive(_ password: String, salt: Data, rounds: UInt32) -> Data? {
        let pass = Array(password.utf8)
        var out = Data(count: 32)
        let status = out.withUnsafeMutableBytes { outPtr in
            salt.withUnsafeBytes { saltPtr in
                CCKeyDerivationPBKDF(CCPBKDFAlgorithm(kCCPBKDF2),
                                     pass.map { Int8(bitPattern: $0) }, pass.count,
                                     saltPtr.bindMemory(to: UInt8.self).baseAddress, salt.count,
                                     CCPseudoRandomAlgorithm(kCCPRFHmacAlgSHA256), rounds,
                                     outPtr.bindMemory(to: UInt8.self).baseAddress, 32)
            }
        }
        return status == Int32(kCCSuccess) ? out : nil
    }

    static func constantTimeEqual(_ a: Data, _ b: Data) -> Bool {
        guard a.count == b.count else { return false }
        var diff: UInt8 = 0
        for (x, y) in zip(a, b) { diff |= x ^ y }
        return diff == 0
    }
}

enum SecretPresence: Equatable { case present, absent, unavailable }

protocol SecretStorage {
    func read() -> Data?
    func write(_ data: Data) -> Bool
    func delete()
    /// Present, absent, or unreadable right now. Only "absent" may be read as "no password".
    func presence() -> SecretPresence
}

extension SecretStorage {
    func presence() -> SecretPresence { read() == nil ? .absent : .present }
}

struct KeychainStorage: SecretStorage {
    let account: String
    private var query: [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: "Nouri",
         kSecAttrAccount as String: account]
    }

    func read() -> Data? {
        var q = query
        q[kSecReturnData as String] = true
        q[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: AnyObject?
        guard SecItemCopyMatching(q as CFDictionary, &result) == errSecSuccess else { return nil }
        return result as? Data
    }

    func presence() -> SecretPresence {
        var q = query
        q[kSecReturnData as String] = true
        q[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: AnyObject?
        switch SecItemCopyMatching(q as CFDictionary, &result) {
        case errSecSuccess: return .present
        case errSecItemNotFound: return .absent
        default: return .unavailable
        }
    }

    func write(_ data: Data) -> Bool {
        delete()
        var q = query
        q[kSecValueData as String] = data
        q[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        return SecItemAdd(q as CFDictionary, nil) == errSecSuccess
    }

    func delete() { SecItemDelete(query as CFDictionary) }
}

/// For tests: a Keychain that can't be read, as on a locked phone.
final class UnavailableStorage: SecretStorage {
    func read() -> Data? { nil }
    func write(_ data: Data) -> Bool { false }
    func delete() {}
    func presence() -> SecretPresence { .unavailable }
}

/// For tests.
final class MemoryStorage: SecretStorage {
    private var data: Data?
    func read() -> Data? { data }
    func write(_ data: Data) -> Bool { self.data = data; return true }
    func delete() { data = nil }
}
