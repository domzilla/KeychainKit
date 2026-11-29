//
//  Keychain.swift
//  KeychainKit
//
//  Created by Mars on 2019/7/9.
//  Copyright © 2019 Mars. All rights reserved.
//

import Foundation

private let secMatchLimit: String = kSecMatchLimit as String
private let secReturnData: String = kSecReturnData as String
private let secValueData: String = kSecValueData as String
private let secAttrAccessible: String = kSecAttrAccessible as String
private let secClass: String = kSecClass as String
private let secAttrService: String = kSecAttrService as String
private let secAttrGeneric: String = kSecAttrGeneric as String
private let secAttrAccount: String = kSecAttrAccount as String
private let secAttrAccessGroup: String = kSecAttrAccessGroup as String
private let secReturnAttributes: String = kSecReturnAttributes as String

/// Sets ``Keychain/defaultAccessGroup`` from Objective-C.
@objc
public class KeychainAccessGroup: NSObject {
    /// Sets ``Keychain/defaultAccessGroup``. Call it before the first use of ``Keychain/default``.
    ///
    /// - Parameter defaultAccessGroup: The access group, or `nil` for the app's own keychain.
    @objc
    public static func setDefault(_ defaultAccessGroup: String?) {
        Keychain.defaultAccessGroup = defaultAccessGroup
    }
}

/// A `UserDefaults`-like store for strings, `Data`, numbers and `Codable` values in the keychain.
///
/// Items are generic passwords (`kSecClassGenericPassword`) scoped to ``serviceName`` and ``accessGroup``.
/// Strings are stored as UTF-8, numbers as a one-element JSON array, other values as JSON.
/// New items default to ``KeychainItemAccessibility/whenUnlocked``.
///
/// ```swift
/// Keychain.default.set("secret", forKey: "api-token")
/// let token = Keychain.default.string(forKey: "api-token")
/// ```
open class Keychain {
    /// The shared instance, also used by the property wrappers.
    ///
    /// Its service name is the main bundle identifier (or `"Keychain"`), its access group ``defaultAccessGroup``.
    public static let `default` = Keychain()

    /// The service (`kSecAttrService`) all of this instance's items are scoped to.
    public private(set) var serviceName: String

    /// The access group items are shared through, or `nil` for the app's own keychain.
    public private(set) var accessGroup: String?

    private static let defaultServiceName: String = Bundle.main.bundleIdentifier ?? "Keychain"

    /// The access group of ``default``. Set it before the first use of ``default``; later changes have no effect.
    public static var defaultAccessGroup: String?

    // MARK: - Initializers

    /// Creates a keychain whose items are scoped to `serviceName` and, if given, shared through `accessGroup`.
    ///
    /// - Parameters:
    ///   - serviceName: The service (`kSecAttrService`) that scopes this instance's items.
    ///   - accessGroup: The access group to share items through, or `nil` for the app's own keychain.
    public init(serviceName: String, accessGroup: String? = nil) {
        self.serviceName = serviceName
        self.accessGroup = accessGroup
    }

    private convenience init() {
        self.init(serviceName: Keychain.defaultServiceName, accessGroup: Keychain.defaultAccessGroup)
    }

    // MARK: - Querying

    /// Returns whether a value is stored for `key`.
    ///
    /// - Parameters:
    ///   - key: The key to look up.
    ///   - accessibility: If set, only an item with this accessibility matches.
    open func hasValue(
        forKey key: String,
        withAccessibility accessibility: KeychainItemAccessibility? = nil
    )
        -> Bool
    {
        if let _ = data(forKey: key, withAccessibility: accessibility) {
            return true
        }

        return false
    }

    /// Returns the accessibility of the item stored for `key`.
    ///
    /// - Returns: The item's accessibility, or `nil` if there is no item or its level isn't a
    ///   ``KeychainItemAccessibility`` case.
    open func accessibilityOfKey(_ key: String) -> KeychainItemAccessibility? {
        var queryDictionary = self.setupQueryDictionary(forKey: key)
        queryDictionary[secMatchLimit] = kSecMatchLimitOne
        queryDictionary[secReturnAttributes] = kCFBooleanTrue

        var results: AnyObject?
        let status = SecItemCopyMatching(queryDictionary as CFDictionary, &results)

        guard
            status == errSecSuccess,
            let dictionary = results as? [String: AnyObject],
            let accessibility = dictionary[secAttrAccessible] as? String else
        {
            return nil
        }

        return KeychainItemAccessibility.accessbilityForAttributeValue(accessibility as CFString)
    }

    /// Returns the keys of all items in ``serviceName`` and ``accessGroup``, or an empty set if the query fails.
    open func allKeys() -> Set<String> {
        var queryDictionary: [String: Any] = [
            secClass: kSecClassGenericPassword,
            secAttrService: serviceName,
            secReturnAttributes: kCFBooleanTrue!,
            secMatchLimit: kSecMatchLimitAll,
        ]

        if let accessGroup {
            queryDictionary[secAttrAccessGroup] = accessGroup
        }

        var results: AnyObject?
        let status = SecItemCopyMatching(queryDictionary as CFDictionary, &results)

        guard status == errSecSuccess else { return [] }

        var keys = Set<String>()

        if let results = results as? [[String: AnyObject]] {
            keys = results.reduce(into: Set<String>()) {
                (result: inout Set<String>, attr: [String: AnyObject]) in
                #if os(macOS)
                // The account is stored as a string on macOS, see `setupQueryDictionary`.
                if let key = attr[secAttrAccount] as? String {
                    result.insert(key)
                }
                #else
                if
                    let accountData = attr[secAttrAccount] as? Data,
                    let key = String(data: accountData, encoding: .utf8)
                {
                    result.insert(key)
                }
                #endif
            }
        }

        return keys
    }

    // MARK: - Getters

    /// Returns the JSON-decoded value stored for `key`.
    ///
    /// - Note: Numeric types use the numeric overload when the compiler knows the type is `Numeric`.
    ///   From a context where it only knows `Decodable`, this overload is called and can't read stored numbers.
    ///
    /// - Parameters:
    ///   - type: The type to decode.
    ///   - key: The key to look up.
    ///   - accessibility: If set, only an item with this accessibility matches.
    /// - Returns: The value, or `nil` if there is none or decoding fails.
    open func object<T: Decodable>(
        of _: T.Type,
        forKey key: String,
        withAccessibility accessibility: KeychainItemAccessibility? = nil
    )
        -> T?
    {
        guard let data = data(forKey: key, withAccessibility: accessibility) else {
            return nil
        }

        return try? JSONDecoder().decode(T.self, from: data)
    }

    /// Returns the number stored for `key` by the numeric `set` overload, as a one-element JSON array.
    ///
    /// - Parameters:
    ///   - type: The numeric type to decode.
    ///   - key: The key to look up.
    ///   - accessibility: If set, only an item with this accessibility matches.
    /// - Returns: The number, or `nil` if there is none or decoding fails.
    open func object<T: Numeric & Decodable>(
        of _: T.Type,
        forKey key: String,
        withAccessibility accessibility: KeychainItemAccessibility? = nil
    )
        -> T?
    {
        guard let data = data(forKey: key, withAccessibility: accessibility) else {
            return nil
        }

        return (try? JSONDecoder().decode([T].self, from: data))?.first
    }

    /// Returns the UTF-8 string stored for `key`.
    ///
    /// - Parameters:
    ///   - key: The key to look up.
    ///   - accessibility: If set, only an item with this accessibility matches.
    /// - Returns: The string, or `nil` if there is none or the data isn't valid UTF-8.
    open func string(
        forKey key: String,
        withAccessibility accessibility: KeychainItemAccessibility? = nil
    )
        -> String?
    {
        guard let data = data(forKey: key, withAccessibility: accessibility) else {
            return nil
        }

        return String(data: data, encoding: .utf8)
    }

    /// Returns the raw data stored for `key`.
    ///
    /// - Parameters:
    ///   - key: The key to look up.
    ///   - accessibility: If set, only an item with this accessibility matches.
    /// - Returns: The data, or `nil` if there is none or the query fails.
    open func data(
        forKey key: String,
        withAccessibility accessibility: KeychainItemAccessibility? = nil
    )
        -> Data?
    {
        var queryDictionary = self.setupQueryDictionary(forKey: key, withAccessibility: accessibility)

        // Limit result to 1
        queryDictionary[secMatchLimit] = kSecMatchLimitOne

        // Specify we want data only
        queryDictionary[secReturnData] = kCFBooleanTrue

        // Search
        var result: AnyObject?
        let status = SecItemCopyMatching(queryDictionary as CFDictionary, &result)

        return (status == errSecSuccess) ? (result as? Data) : nil
    }

    // MARK: - Setters

    /// Stores `value` as JSON for `key`, replacing any existing value.
    ///
    /// - Note: Numeric types use the numeric overload when the compiler knows the type is `Numeric`.
    ///
    /// - Parameters:
    ///   - value: The value to store.
    ///   - key: The key to store it under.
    ///   - accessibility: The item's accessibility. `nil` uses ``KeychainItemAccessibility/whenUnlocked``
    ///     for a new item and keeps the level of an existing one.
    /// - Returns: `true` on success, `false` if encoding or the keychain operation fails.
    @discardableResult
    open func set(
        _ value: some Encodable,
        forKey key: String,
        withAccessibility accessibility: KeychainItemAccessibility? = nil
    )
        -> Bool
    {
        guard let data = try? JSONEncoder().encode(value) else { return false }

        return self.set(data, forKey: key, withAccessibility: accessibility)
    }

    /// Stores the number `value` as a one-element JSON array for `key`, replacing any existing value.
    ///
    /// - Parameters:
    ///   - value: The number to store.
    ///   - key: The key to store it under.
    ///   - accessibility: The item's accessibility. `nil` uses ``KeychainItemAccessibility/whenUnlocked``
    ///     for a new item and keeps the level of an existing one.
    /// - Returns: `true` on success, `false` if encoding or the keychain operation fails.
    @discardableResult
    open func set(
        _ value: some Numeric & Encodable,
        forKey key: String,
        withAccessibility accessibility: KeychainItemAccessibility? = nil
    )
        -> Bool
    {
        guard let data = try? JSONEncoder().encode([value]) else { return false }

        return self.set(data, forKey: key, withAccessibility: accessibility)
    }

    /// Stores `value` as UTF-8 for `key`, replacing any existing value.
    ///
    /// - Parameters:
    ///   - value: The string to store.
    ///   - key: The key to store it under.
    ///   - accessibility: The item's accessibility. `nil` uses ``KeychainItemAccessibility/whenUnlocked``
    ///     for a new item and keeps the level of an existing one.
    /// - Returns: `true` on success, `false` if the keychain operation fails.
    @discardableResult
    open func set(
        _ value: String,
        forKey key: String,
        withAccessibility accessibility: KeychainItemAccessibility? = nil
    )
        -> Bool
    {
        guard let data = value.data(using: .utf8) else { return false }

        return self.set(data, forKey: key, withAccessibility: accessibility)
    }

    /// Stores `value` for `key`, replacing any existing value.
    ///
    /// - Parameters:
    ///   - value: The data to store.
    ///   - key: The key to store it under.
    ///   - accessibility: The item's accessibility. `nil` uses ``KeychainItemAccessibility/whenUnlocked``
    ///     for a new item and keeps the level of an existing one.
    /// - Returns: `true` on success, `false` if the keychain operation fails.
    @discardableResult
    open func set(
        _ value: Data,
        forKey key: String,
        withAccessibility accessibility: KeychainItemAccessibility? = nil
    )
        -> Bool
    {
        var queryDictionary: [String: Any] = self.setupQueryDictionary(forKey: key, withAccessibility: accessibility)
        queryDictionary[secValueData] = value

        if accessibility == nil {
            // Default protection level. The data is only valid when the device is unlocked.
            queryDictionary[secAttrAccessible] = KeychainItemAccessibility.whenUnlocked.keychainAttrValue
        }

        let status = SecItemAdd(queryDictionary as CFDictionary, nil)

        if status == errSecSuccess {
            return true
        } else if status == errSecDuplicateItem {
            return self.update(value, forKey: key, withAccessibility: accessibility)
        } else {
            return false
        }
    }

    // MARK: - Removal

    /// Removes the item stored for `key`.
    ///
    /// - Parameters:
    ///   - key: The key to remove.
    ///   - accessbility: If set, only an item with this accessibility matches.
    /// - Returns: `true` if an item was removed, `false` if none was found or the operation fails.
    @discardableResult
    open func removeObject(
        forKey key: String,
        withAccessibility accessbility: KeychainItemAccessibility? = nil
    )
        -> Bool
    {
        let queryDictionary: [String: Any] = self.setupQueryDictionary(forKey: key, withAccessibility: accessbility)
        let status = SecItemDelete(queryDictionary as CFDictionary)

        return status == errSecSuccess
    }

    /// Removes all items in ``serviceName`` and ``accessGroup``.
    ///
    /// - Returns: `true` on success, `false` if there was nothing to remove or the operation fails.
    @discardableResult
    open func removeAllKeys() -> Bool {
        var queryDictionary: [String: Any] = [secClass: kSecClassGenericPassword]
        queryDictionary[secAttrService] = self.serviceName
        #if os(macOS)
        // The file based macOS keychain deletes only the first match unless told otherwise.
        queryDictionary[secMatchLimit] = kSecMatchLimitAll
        #endif

        if let accessGroup {
            queryDictionary[secAttrAccessGroup] = accessGroup
        }

        let status = SecItemDelete(queryDictionary as CFDictionary)

        return status == errSecSuccess
    }

    /// Removes every keychain item the app can access: passwords, certificates, keys and identities,
    /// in every service and access group.
    ///
    /// - Warning: Also deletes items KeychainKit didn't create, including those shared with other apps.
    ///   Meant for development and testing. Use ``removeAllKeys()`` to clear one instance.
    open class func wipeKeychain() {
        self.deleteKeychainSecClass(kSecClassGenericPassword)
        self.deleteKeychainSecClass(kSecClassInternetPassword)
        self.deleteKeychainSecClass(kSecClassCertificate)
        self.deleteKeychainSecClass(kSecClassKey)
        self.deleteKeychainSecClass(kSecClassIdentity)
    }

    // MARK: - Private Methods

    @discardableResult
    private class func deleteKeychainSecClass(
        _ destSecClass: AnyObject
    )
        -> Bool
    {
        var queryDictionary: [String: Any] = [secClass: destSecClass]
        #if os(macOS)
        // The file based macOS keychain deletes only the first match unless told otherwise.
        queryDictionary[secMatchLimit] = kSecMatchLimitAll
        #endif

        let status = SecItemDelete(queryDictionary as CFDictionary)

        return status == errSecSuccess
    }

    private func update(
        _ value: Data,
        forKey key: String,
        withAccessibility accessbility: KeychainItemAccessibility? = nil
    )
        -> Bool
    {
        // Accessibility is not part of the item's primary key: match without it so an existing
        // item with a different level is found, and apply the new level in the update.
        let queryDictionary = self.setupQueryDictionary(forKey: key, withAccessibility: nil)
        var updateDictionary: [String: Any] = [secValueData: value]

        if let accessbility {
            updateDictionary[secAttrAccessible] = accessbility.keychainAttrValue
        }

        let status = SecItemUpdate(
            queryDictionary as CFDictionary, updateDictionary as CFDictionary
        )

        return status == errSecSuccess
    }

    private func setupQueryDictionary(
        forKey key: String,
        withAccessibility accessibility: KeychainItemAccessibility? = nil
    )
        -> [String: Any]
    {
        var queryDictionary: [String: Any] = [secClass: kSecClassGenericPassword]
        queryDictionary[secAttrService] = self.serviceName

        if let accessibility {
            queryDictionary[secAttrAccessible] = accessibility.keychainAttrValue
        }

        if let accessGroup {
            queryDictionary[secAttrAccessGroup] = accessGroup
        }

        let encodedKey = key.data(using: .utf8)

        queryDictionary[secAttrGeneric] = encodedKey
        #if os(macOS)
        // The file based macOS keychain stores a `Data` account as NULL, so every key would
        // collide with the first item stored. The account must be a string there.
        queryDictionary[secAttrAccount] = key
        #else
        queryDictionary[secAttrAccount] = encodedKey
        #endif

        return queryDictionary
    }
}
