import Foundation
import Security

/// The OpenRouter key for the transformer editor. The saved names date from 1.0.13 and stay, so a saved key keeps working.
enum ModelKey {
    private static var account: [String: Any] {
        [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: "com.clozach.unimagic.openrouter",
         kSecAttrAccount as String: "category-generator"]
    }

    static func read() throws -> String? {
        var query = account
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess, let data = item as? Data, let key = String(data: data, encoding: .utf8) else {
            throw CollectionError.message("Unlock your device to read your OpenRouter key.")
        }
        return key
    }

    static func save(_ value: String) throws {
        let key = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else { throw CollectionError.message("Enter an OpenRouter API key.") }
        let attrs: [String: Any] = [kSecValueData as String: Data(key.utf8),
                                    kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly]
        var status = SecItemUpdate(account as CFDictionary, attrs as CFDictionary)
        if status == errSecItemNotFound {
            status = SecItemAdd(account.merging(attrs) { _, new in new } as CFDictionary, nil)
        }
        guard status == errSecSuccess else { throw CollectionError.message("Could not save your OpenRouter key in Keychain.") }
    }

    static func forget() throws {
        let status = SecItemDelete(account as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else { throw CollectionError.message("Could not remove the saved key.") }
    }
}
