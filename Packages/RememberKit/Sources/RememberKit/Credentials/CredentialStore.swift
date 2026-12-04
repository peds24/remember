import Foundation
import Security
import Synchronization

public enum CredentialKey: String, Sendable, CaseIterable {
    case googleBooksKey
    case metronUsername
    case metronPassword
}

/// Where my Google key and Metron login live. Never in the repo or the build.
public protocol CredentialStore: Sendable {
    func get(_ key: CredentialKey) -> String?
    /// Saves a value. nil or "" deletes it.
    func set(_ value: String?, for key: CredentialKey) throws
}

public struct KeychainError: Error, Equatable, Sendable {
    public let status: OSStatus
}

/// The macOS Keychain, as generic passwords under the app's bundle ID.
///
/// It uses the file-based keychain, not the data-protection one, which needs
/// an entitlement an ad-hoc-signed app doesn't have. That also means macOS
/// may ask to allow access again after an update.
public final class KeychainCredentialStore: CredentialStore {
    private let service: String

    public init(service: String = "com.peds24.remember") {
        self.service = service
    }

    public func get(_ key: CredentialKey) -> String? {
        var query = baseQuery(key)
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: AnyObject?
        // Any failure, including a denied prompt, reads as no value.
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    public func set(_ value: String?, for key: CredentialKey) throws {
        guard let value, !value.isEmpty else {
            let status = SecItemDelete(baseQuery(key) as CFDictionary)
            guard status == errSecSuccess || status == errSecItemNotFound else {
                throw KeychainError(status: status)
            }
            return
        }
        let data = Data(value.utf8)
        var add = baseQuery(key)
        add[kSecValueData as String] = data
        var status = SecItemAdd(add as CFDictionary, nil)
        if status == errSecDuplicateItem {
            status = SecItemUpdate(baseQuery(key) as CFDictionary,
                                   [kSecValueData as String: data] as CFDictionary)
        }
        guard status == errSecSuccess else { throw KeychainError(status: status) }
    }

    private func baseQuery(_ key: CredentialKey) -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key.rawValue,
        ]
    }
}

/// For tests and previews.
public final class InMemoryCredentialStore: CredentialStore {
    private let values: Mutex<[CredentialKey: String]>

    public init(_ values: [CredentialKey: String] = [:]) {
        self.values = Mutex(values)
    }

    public func get(_ key: CredentialKey) -> String? {
        values.withLock { $0[key] }
    }

    public func set(_ value: String?, for key: CredentialKey) throws {
        values.withLock { stored in
            if let value, !value.isEmpty { stored[key] = value } else { stored[key] = nil }
        }
    }
}
