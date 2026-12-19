import Foundation

// MARK: - 错误

enum APIClientError: LocalizedError {
    case network
    case server(String)
    case unauthorized(String)

    var errorDescription: String? {
        switch self {
        case .network:
            return "网络连接失败，请检查网络后重试"
        case .server(let message), .unauthorized(let message):
            return message
        }
    }
}

// MARK: - 响应模型

struct APIUser: Codable, Equatable {
    let id: Int64
    let phoneMasked: String
    let nickname: String
    let createdAt: String

    enum CodingKeys: String, CodingKey {
        case id
        case phoneMasked = "phone_masked"
        case nickname
        case createdAt = "created_at"
    }
}

struct APIAuthBundle: Codable {
    let accessToken: String
    let expiresIn: Int
    let user: APIUser

    enum CodingKeys: String, CodingKey {
        case accessToken = "access_token"
        case expiresIn = "expires_in"
        case user
    }
}

struct APIChildSnapshot: Codable, Equatable {
    let id: Int64
    let avatarCode: String
    let nickname: String
    let age: Int
    let dailyLimitMin: Int

    enum CodingKeys: String, CodingKey {
        case id
        case avatarCode = "avatar_code"
        case nickname
        case age
        case dailyLimitMin = "daily_limit_min"
    }
}

struct APIProgressSnapshot: Codable, Equatable {
    let wordID: String
    let status: Int
    let correctCount: Int
    let wrongCount: Int
    let streakCount: Int
    let spellCount: Int?
    let reviewIntervalDays: Int
    let nextReviewAt: String?
    let masteryScore: Int

    enum CodingKeys: String, CodingKey {
        case wordID = "word_id"
        case status
        case correctCount = "correct_count"
        case wrongCount = "wrong_count"
        case streakCount = "streak_count"
        case spellCount = "spell_count"
        case reviewIntervalDays = "review_interval_days"
        case nextReviewAt = "next_review_at"
        case masteryScore = "mastery_score"
    }
}

struct APIStatsSnapshot: Codable, Equatable {
    let learnedWordCount: Int
    let masteredWordCount: Int
    let totalWordCount: Int
    let todayMinutes: Int
    let minutesThisWeek: Int
    let weeklyMinutes: [Double]
    let dueReviewWordIDs: [String]

    enum CodingKeys: String, CodingKey {
        case learnedWordCount = "learned_word_count"
        case masteredWordCount = "mastered_word_count"
        case totalWordCount = "total_word_count"
        case todayMinutes = "today_minutes"
        case minutesThisWeek = "minutes_this_week"
        case weeklyMinutes = "weekly_minutes"
        case dueReviewWordIDs = "due_review_word_ids"
    }
}

struct APILearningPosition: Codable, Equatable {
    let familyCode: String
    let wordSpelling: String
    let stage: Int

    enum CodingKeys: String, CodingKey {
        case familyCode = "family_code"
        case wordSpelling = "word_spelling"
        case stage
    }
}

struct APISnapshot: Codable, Equatable {
    let user: APIUser
    let child: APIChildSnapshot?
    let completedFamilies: [String]
    let collectedMonsters: [String]
    let progress: [String: APIProgressSnapshot]
    let stats: APIStatsSnapshot
    let learningPosition: APILearningPosition?

    enum CodingKeys: String, CodingKey {
        case user
        case child
        case completedFamilies = "completed_families"
        case collectedMonsters = "collected_monsters"
        case progress
        case stats
        case learningPosition = "learning_position"
    }
}

struct APIWord: Codable, Equatable {
    let id: String
    let spelling: String
    let meaning: String
    let image: String
    let imageURL: String
    let emoji: String
    let audio: String

    enum CodingKeys: String, CodingKey {
        case id, spelling, meaning, image, emoji, audio
        case imageURL = "image_url"
    }
}

struct APIWordFamily: Codable, Equatable {
    let id: String
    let title: String
    let titleCN: String
    let monster: String
    let monsterImage: String
    let monsterName: String
    let words: [APIWord]

    enum CodingKeys: String, CodingKey {
        case id, title, monster, words
        case titleCN = "title_cn"
        case monsterImage = "monster_image"
        case monsterName = "monster_name"
    }
}

struct APIWordPack: Codable, Equatable {
    let families: [APIWordFamily]
}

// MARK: - 日期解析

enum APIDate {
    private static let withFraction: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()

    private static let plain: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime]
        return f
    }()

    static func parse(_ value: String?) -> Date? {
        guard let value, !value.isEmpty else { return nil }
        if let date = withFraction.date(from: value) { return date }
        if let date = plain.date(from: value) { return date }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSS'Z'"
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        return formatter.date(from: value)
    }
}

// MARK: - API 客户端

final class APIClient: @unchecked Sendable {
    static let shared = APIClient()

    private let baseURL = URL(string: "https://api.awen.life/wm")!
    private let session: URLSession

    var token: String?
    var cachedMaskedPhone: String?
    var onUnauthorized: (() -> Void)?

    private init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 20
        config.timeoutIntervalForResource = 30
        session = URLSession(configuration: config)
    }

    func register(phone: String, password: String) async throws -> APIAuthBundle {
        try await send("POST", "/v1/auth/register",
                       body: ["phone": phone, "password": password],
                       authorized: false)
    }

    func login(phone: String, password: String) async throws -> APIAuthBundle {
        try await send("POST", "/v1/auth/login",
                       body: ["phone": phone, "password": password],
                       authorized: false)
    }

    func logoutRequest() async {
        if let _: [String: Bool] = try? await send("POST", "/v1/auth/logout", body: [:], authorized: true) {
            return
        }
    }

    func fetchState() async throws -> APISnapshot {
        try await send("GET", "/v1/state", authorized: true)
    }

    func fetchWordPack() async throws -> APIWordPack {
        try await send("GET", "/v1/wordpack", authorized: true)
    }

    /// 数据库里的 image_url 可以是相对路径（/v1/word-image/...）或完整外链。
    func resolveMediaURL(_ value: String) -> URL? {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        if trimmed.hasPrefix("http://") || trimmed.hasPrefix("https://") {
            return URL(string: trimmed)
        }
        if trimmed.hasPrefix("/") {
            return URL(string: baseURL.absoluteString + trimmed)
        }
        return URL(string: trimmed)
    }

    func send<T: Decodable>(_ method: String, _ path: String, body: [String: Any]? = nil, authorized: Bool) async throws -> T {
        guard let url = URL(string: baseURL.absoluteString + path) else {
            throw APIClientError.network
        }
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        if let body {
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = try JSONSerialization.data(withJSONObject: body)
        }
        if authorized, let token {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch {
            throw APIClientError.network
        }
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard let envelope = try? JSONDecoder().decode(Envelope<T>.self, from: data) else {
            if status == 401 {
                throw APIClientError.unauthorized("登录已失效，请重新登录")
            }
            throw APIClientError.server("服务器返回异常，请稍后重试")
        }
        if envelope.code == 0, let payload = envelope.data {
            return payload
        }
        if status == 401 || envelope.code == 40101 || envelope.code == 40102 {
            if authorized {
                DispatchQueue.main.async { [weak self] in self?.onUnauthorized?() }
            }
            throw APIClientError.unauthorized(envelope.msg.isEmpty ? "登录已失效，请重新登录" : envelope.msg)
        }
        throw APIClientError.server(envelope.msg.isEmpty ? "请求失败" : envelope.msg)
    }
}

private struct Envelope<T: Decodable>: Decodable {
    let code: Int
    let msg: String
    let data: T?
}