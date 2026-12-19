import Foundation
import Observation

/// 本机钥匙串只保存登录凭证（token）和手机号，不保存密码，也不保存学习数据。
struct StoredSession: Codable, Equatable {
    var phone: String
    var token: String
    var userID: Int64

    var maskedPhone: String {
        guard phone.count == 11 else { return phone }
        return "\(phone.prefix(3))****\(phone.suffix(4))"
    }
}

@Observable
final class AuthStore {
    private static let sessionKey = "wm.session.v2"
    private(set) var session: StoredSession?

    var isLoggedIn: Bool { session != nil }
    var token: String? { session?.token }
    var maskedPhone: String {
        if let session { return session.maskedPhone }
        if let masked = APIClient.shared.cachedMaskedPhone { return masked }
        return ""
    }

    init() {
        if let data = KeychainStore.load(account: Self.sessionKey),
           let decoded = try? JSONDecoder().decode(StoredSession.self, from: data) {
            session = decoded
            APIClient.shared.token = decoded.token
            APIClient.shared.cachedMaskedPhone = decoded.maskedPhone
        }
        APIClient.shared.onUnauthorized = { [weak self] in
            self?.logout()
        }
    }

    func register(phone: String, password: String) async throws {
        guard Validation.isPhoneValid(phone), Validation.isPasswordValid(password) else {
            throw AuthError.invalidCredentials
        }
        do {
            let bundle = try await APIClient.shared.register(phone: phone, password: password)
            save(StoredSession(phone: phone, token: bundle.accessToken, userID: bundle.user.id))
        } catch let error as APIClientError {
            throw Self.map(error)
        }
    }

    func login(phone: String, password: String) async throws {
        guard Validation.isPhoneValid(phone), Validation.isPasswordValid(password) else {
            throw AuthError.invalidCredentials
        }
        do {
            let bundle = try await APIClient.shared.login(phone: phone, password: password)
            save(StoredSession(phone: phone, token: bundle.accessToken, userID: bundle.user.id))
        } catch let error as APIClientError {
            throw Self.map(error)
        }
    }

    func logout() {
        session = nil
        APIClient.shared.token = nil
        APIClient.shared.cachedMaskedPhone = nil
        KeychainStore.delete(account: Self.sessionKey)
    }

    private func save(_ stored: StoredSession) {
        session = stored
        APIClient.shared.token = stored.token
        APIClient.shared.cachedMaskedPhone = stored.maskedPhone
        if let data = try? JSONEncoder().encode(stored) {
            KeychainStore.save(data, account: Self.sessionKey)
        }
    }

    private static func map(_ error: APIClientError) -> AuthError {
        switch error {
        case .network:
            return .network
        case .server(let message), .unauthorized(let message):
            if message.contains("已经注册") { return .phoneAlreadyRegistered }
            if message.contains("密码不") || message.contains("密码错") { return .invalidCredentials }
            return .message(message)
        }
    }
}

/// 满足设计系统里 AuthService 协议的真实后端实现。
final class RemoteAuthService: AuthService, @unchecked Sendable {
    private let store: AuthStore

    init(store: AuthStore) {
        self.store = store
    }

    func login(phone: String, password: String) async throws -> Session {
        do {
            try await store.login(phone: phone, password: password)
            return Session(userID: "\(store.session?.userID ?? 0)", token: store.token ?? "")
        } catch let error as AuthError {
            throw error
        } catch {
            throw AuthError.network
        }
    }

    func register(phone: String, password: String) async throws -> Session {
        do {
            try await store.register(phone: phone, password: password)
            return Session(userID: "\(store.session?.userID ?? 0)", token: store.token ?? "")
        } catch let error as AuthError {
            throw error
        } catch {
            throw AuthError.network
        }
    }
}