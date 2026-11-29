//
//  KeychainItem.swift
//  KeychainKit
//
//  Created by Mars on 2019/9/22.
//  Copyright © 2019 Mars. All rights reserved.
//

import Foundation

/// Stores a `String` as UTF-8 in ``Keychain/default`` under ``key``.
///
/// ```swift
/// @KeychainStoreString(key: "com.example.apiToken")
/// var apiToken: String?
/// ```
///
/// - Note: Assigning `nil` does not remove the item. Use the projected value instead:
///   `$apiToken.removeObject(forKey: "com.example.apiToken")`.
@propertyWrapper
public struct KeychainStoreString {
    /// The keychain key the value is stored under.
    public let key: String

    /// Creates a wrapper that stores its value under `key` in ``Keychain/default``.
    public init(key: String) {
        self.key = key
    }

    /// The stored string, or `nil` if none exists. Assigning `nil` does nothing.
    public var wrappedValue: String? {
        get {
            Keychain.default.string(forKey: self.key)
        }

        set {
            guard let v = newValue else { return }

            Keychain.default.set(v, forKey: self.key)
        }
    }

    /// ``Keychain/default``, reached through `$property`, for operations like removal.
    public var projectedValue: Keychain {
        Keychain.default
    }
}

/// Stores a number in ``Keychain/default`` under ``key``, as a one-element JSON array.
///
/// ```swift
/// @KeychainStoreNumber<Int>(key: "com.example.loginCount")
/// var loginCount: Int?
/// ```
///
/// - Note: Assigning `nil` does not remove the item. Use the projected value instead:
///   `$loginCount.removeObject(forKey: "com.example.loginCount")`.
@propertyWrapper
public struct KeychainStoreNumber<T: Numeric & Codable> {
    /// The keychain key the value is stored under.
    public let key: String

    /// Creates a wrapper that stores its value under `key` in ``Keychain/default``.
    public init(key: String) {
        self.key = key
    }

    /// The stored number, or `nil` if none exists or it can't be decoded. Assigning `nil` does nothing.
    public var wrappedValue: T? {
        get {
            Keychain.default.object(of: T.self, forKey: self.key)
        }

        set {
            guard let v = newValue else { return }

            Keychain.default.set(v, forKey: self.key)
        }
    }

    /// ``Keychain/default``, reached through `$property`, for operations like removal.
    public var projectedValue: Keychain {
        Keychain.default
    }
}

/// Stores a `Codable` value as JSON in ``Keychain/default`` under ``key``.
///
/// ```swift
/// @KeychainStoreObject<UserCredentials>(key: "com.example.credentials")
/// var credentials: UserCredentials?
/// ```
///
/// - Note: Assigning `nil` does not remove the item. Use the projected value instead:
///   `$credentials.removeObject(forKey: "com.example.credentials")`.
/// - Note: Use ``KeychainStoreNumber`` for numbers. The two store numbers in incompatible formats.
@propertyWrapper
public struct KeychainStoreObject<T: Codable> {
    /// The keychain key the value is stored under.
    public let key: String

    /// Creates a wrapper that stores its value under `key` in ``Keychain/default``.
    public init(key: String) {
        self.key = key
    }

    /// The stored value, or `nil` if none exists or it can't be decoded. Assigning `nil` does nothing.
    public var wrappedValue: T? {
        get {
            Keychain.default.object(of: T.self, forKey: self.key)
        }

        set {
            guard let v = newValue else { return }

            Keychain.default.set(v, forKey: self.key)
        }
    }

    /// ``Keychain/default``, reached through `$property`, for operations like removal.
    public var projectedValue: Keychain {
        Keychain.default
    }
}
