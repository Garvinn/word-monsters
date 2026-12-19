import Foundation
import Security

/// 登录凭证优先存钥匙串。未签名模拟器构建或缺少钥匙串权限时，
/// 回退到应用沙盒内的 UserDefaults（仅存登录 token，不存学习数据）。
enum KeychainStore {
    private static let service = "life.awen.wordmonsters"
    private static let fallbackPrefix = "wm.secure."

    static func save(_ data: Data, account: String) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        SecItemDelete(query as CFDictionary)
        var add = query
        add[kSecValueData as String] = data
        add[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        let status = SecItemAdd(add as CFDictionary, nil)
        if status == errSecSuccess {
            UserDefaults.standard.removeObject(forKey: fallbackPrefix + account)
        } else {
            UserDefaults.standard.set(data, forKey: fallbackPrefix + account)
        }
    }

    static func load(account: String) -> Data? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        if status == errSecSuccess, let data = result as? Data {
            return data
        }
        // 未签名构建、模拟器无钥匙串权限，或钥匙串暂无记录时，回退读取沙盒内的登录凭证。
        return UserDefaults.standard.data(forKey: fallbackPrefix + account)
    }

    static func delete(account: String) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        SecItemDelete(query as CFDictionary)
        UserDefaults.standard.removeObject(forKey: fallbackPrefix + account)
    }
}
