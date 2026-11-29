//
//  KeychainItemAccesssibility.swift
//  KeychainKit
//
//  Created by Mars on 2019/7/9.
//  Copyright © 2019 Mars. All rights reserved.
//

import Foundation

protocol KeychainAttrReprentable {
    var keychainAttrValue: CFString { get }
}

/// When a keychain item can be read, mapping to the Security framework's `kSecAttrAccessible*` constants.
///
/// `ThisDeviceOnly` levels keep the item out of backups and device migration.
/// New items stored without an explicit level use ``whenUnlocked``.
public enum KeychainItemAccessibility {
    /// Readable after the first unlock until the next restart, so also from the background.
    /// Maps to `kSecAttrAccessibleAfterFirstUnlock`.
    case afterFirstUnlock

    /// Like ``afterFirstUnlock``, but never leaves this device.
    /// Maps to `kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`.
    case afterFirstUnlockThisDeviceOnly

    /// Readable only while unlocked, requires a device passcode, and never leaves this device.
    /// Maps to `kSecAttrAccessibleWhenPasscodeSetThisDeviceOnly`.
    ///
    /// - Warning: The item is permanently deleted when the user removes the device passcode.
    case whenPasscodeSetThisDeviceOnly

    /// Readable only while the device is unlocked. The default for new items.
    /// Maps to `kSecAttrAccessibleWhenUnlocked`.
    case whenUnlocked

    /// Like ``whenUnlocked``, but never leaves this device.
    /// Maps to `kSecAttrAccessibleWhenUnlockedThisDeviceOnly`.
    case whenUnlockedThisDeviceOnly

    static func accessbilityForAttributeValue(_ keychainAttrValue: CFString) -> KeychainItemAccessibility? {
        for (key, value) in keychainAccessibilityLookup {
            if value == keychainAttrValue {
                return key
            }
        }

        return nil
    }
}

extension KeychainItemAccessibility: KeychainAttrReprentable {
    var keychainAttrValue: CFString {
        keychainAccessibilityLookup[self]!
    }
}

private let keychainAccessibilityLookup: [KeychainItemAccessibility: CFString] = [
    .afterFirstUnlock: kSecAttrAccessibleAfterFirstUnlock,
    .afterFirstUnlockThisDeviceOnly: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
    .whenPasscodeSetThisDeviceOnly: kSecAttrAccessibleWhenPasscodeSetThisDeviceOnly,
    .whenUnlocked: kSecAttrAccessibleWhenUnlocked,
    .whenUnlockedThisDeviceOnly: kSecAttrAccessibleWhenUnlockedThisDeviceOnly,
]
