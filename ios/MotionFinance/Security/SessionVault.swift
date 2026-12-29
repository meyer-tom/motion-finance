import CryptoKit
import Foundation

/// Garde le jeton de session et l'empreinte du code. Le mot de passe n'est jamais conservé.
struct SessionVault {
    private static let installedKey = "installed"

    init() {
        // Le Trousseau survit à la suppression de l'app : on repart de zéro à la réinstallation.
        if !UserDefaults.standard.bool(forKey: Self.installedKey) {
            Keychain.clear()
            UserDefaults.standard.set(true, forKey: Self.installedKey)
        }
    }

    var token: String? {
        Keychain.read(.token).flatMap { String(data: $0, encoding: .utf8) }
    }

    var hasCode: Bool { Keychain.read(.codeHash) != nil }

    var policy: PinPolicy {
        PinPolicy(failures: Keychain.read(.failures)?.first.map(Int.init) ?? 0)
    }

    @discardableResult
    func save(token: String) -> Bool {
        Keychain.write(Data(token.utf8), for: .token)
    }

    func save(policy: PinPolicy) {
        Keychain.write(Data([UInt8(clamping: policy.failures)]), for: .failures)
    }

    @discardableResult
    func save(code: String) -> Bool {
        let salt = SymmetricKey(size: .bits256).withUnsafeBytes { Data($0) }
        save(policy: PinPolicy())
        return Keychain.write(salt, for: .codeSalt) && Keychain.write(hash(code, salt: salt), for: .codeHash)
    }

    func matches(code: String) -> Bool {
        guard let salt = Keychain.read(.codeSalt), let expected = Keychain.read(.codeHash) else { return false }
        return hash(code, salt: salt) == expected
    }

    func clear() { Keychain.clear() }

    private func hash(_ code: String, salt: Data) -> Data {
        Data(SHA256.hash(data: salt + Data(code.utf8)))
    }
}
