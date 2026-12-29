import Foundation
import Security

/// Trousseau iOS : lisible seulement iPhone déverrouillé, jamais copié vers un autre appareil.
enum Keychain {
    enum Key: String, CaseIterable {
        case token, codeSalt, codeHash, failures
    }

    private static let service = "MotionFinance"

    private static func query(_ key: Key) -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key.rawValue,
        ]
    }

    static func read(_ key: Key) -> Data? {
        var request = query(key)
        request[kSecReturnData as String] = true
        request[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: CFTypeRef?
        guard SecItemCopyMatching(request as CFDictionary, &result) == errSecSuccess else { return nil }
        return result as? Data
    }

    @discardableResult
    static func write(_ data: Data, for key: Key) -> Bool {
        SecItemDelete(query(key) as CFDictionary)
        var item = query(key)
        item[kSecValueData as String] = data
        item[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        return SecItemAdd(item as CFDictionary, nil) == errSecSuccess
    }

    static func clear() {
        for key in Key.allCases {
            SecItemDelete(query(key) as CFDictionary)
        }
    }
}
