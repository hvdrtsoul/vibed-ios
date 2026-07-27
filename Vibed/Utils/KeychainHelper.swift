//
//  KeychainHelper.swift
//  Vibed
//
//  Created by Глеб Чубаров on 20.05.2025.
//

import Foundation
import CryptoKit
import Security

class KeychainHelper {
    static func save(key data: Data, service: String, account: String) {
        let query: [String:Any] = [
            kSecClass              as String: kSecClassGenericPassword,
            kSecAttrService        as String: service,
            kSecAttrAccount        as String: account,
            kSecValueData          as String: data,
            kSecAttrAccessible     as String: kSecAttrAccessibleAfterFirstUnlock
        ]
        SecItemDelete(query as CFDictionary)  // чтобы не дублировать
        SecItemAdd(query as CFDictionary, nil)
    }

    static func load(service: String, account: String) -> Data? {
        let query: [String:Any] = [
            kSecClass               as String: kSecClassGenericPassword,
            kSecAttrService         as String: service,
            kSecAttrAccount         as String: account,
            kSecReturnData          as String: true,
            kSecMatchLimit          as String: kSecMatchLimitOne
        ]
        var dataTypeRef: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &dataTypeRef)
        guard status == errSecSuccess else { return nil }
        return dataTypeRef as? Data
    }
}
