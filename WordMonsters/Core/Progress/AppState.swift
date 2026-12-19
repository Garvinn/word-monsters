import Foundation
import Observation
import SwiftUI

struct WordProgress: Codable, Equatable, Sendable {
    var wordID: String
    /// 0 未学 / 1 学习中 / 2 已掌握
    var status: Int = 0
    var correctCount: Int = 0
    var wrongCount: Int = 0
    var streakCount: Int = 0
    /// 拼词玩法正确完成的累计次数；前 2 次显示方框字母提示，第 3 次起为空白模式。
    var spellCount: Int = 0
    var reviewIntervalDays: Int = 1
    var nextReviewAt: Date?
    var masteryScore: Int = 0
}

struct LearningPosition: Equatable, Sendable {
    var familyID: String
    var wordID: String
    /// 1 听一听 / 2 拼第一遍 / 3 拼第二遍 / 4 空白挑战 / 5 描一描 / 6 读一读 / 7 喂一喂
    var stage: Int
}

struct ServerStats: Equatable, Sendable {
    var learnedWordCount: Int = 0
    var masteredWordCount: Int = 0
    var totalWordCount: Int = 0
    var todayMinutes: Int = 0
    var minutesThisWeek: Int = 0
    var weeklyMinutes: [Double] = Array(repeating: 0, count: 7)
    var dueReviewWordIDs: [String] = []
}

/// 所有学习数据都以服务器 MySQL 为准；本类不保存任何本地学习数据文件。
@Observable
final class AppState {
    private(set) var pack: WordPack
    var child: ChildProfile?
    var completedFamilyIDs: [String] = []
    var collectedMonsters: [String] = []
    var progress: [String: WordProgress] = [:]
    var learningPosition: LearningPosition?
    var dailyLimitMinutes: Int = 15
    var soundEnabled: Bool = true
    var hapticsEnabled: Bool = true
    /// 仅保留在本次运行内，用来决定首次登录后是否展示引导；不落本地磁盘。
    var hasFinishedTutorial: Bool = false
    private(set) var stats = ServerStats()
    private(set) var isLoaded = false
    private(set) var isPackLoaded = false
    private(set) var isSyncing = false
    var lastError: String?

    /// 刚才答对的单词数量，本轮结束展示用。
    var sessionStars: Int = 0

    init(pack: WordPack? = nil) {
        // 词库不再内置：登录后从服务器 MySQL 动态拉取。
        self.pack = pack ?? .empty
        self.isPackLoaded = pack != nil
        // 升级到云端存储后，清掉旧版本可能残留的本地数据文件与本地账号。
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
        if let base {
            let oldState = base.appendingPathComponent("WordMonsters", isDirectory: true)
                .appendingPathComponent("state.json")
            try? FileManager.default.removeItem(at: oldState)
        }
        KeychainStore.delete(account: "wm.account.v1")
    }

    // MARK: - 服务器同步

    @discardableResult
    func refreshState() async -> Bool {
        isSyncing = true
        defer { isSyncing = false }
        do {
            async let stateTask = APIClient.shared.fetchState()
            async let packTask = APIClient.shared.fetchWordPack()
            let (snapshot, packDTO) = try await (stateTask, packTask)
            apply(snapshot)
            applyPack(packDTO)
            isLoaded = true
            lastError = nil
            return true
        } catch {
            report(error)
            return false
        }
    }

    private func applyPack(_ dto: APIWordPack) {
        let api = APIClient.shared
        let families = dto.families.map { family in
            WordFamily(
                id: family.id,
                title: family.title,
                titleCN: family.titleCN,
                monster: family.monster,
                monsterImage: family.monsterImage,
                monsterName: family.monsterName,
                words: family.words.map { word in
                    Word(
                        id: word.id,
                        spelling: word.spelling,
                        image: word.image,
                        imageURL: api.resolveMediaURL(word.imageURL),
                        emoji: word.emoji.isEmpty ? nil : word.emoji,
                        meaning: word.meaning,
                        audio: word.audio.isEmpty ? nil : word.audio,
                        audioURL: api.resolveMediaURL(word.audio)
                    )
                }
            )
        }
        pack = WordPack(families: families)
        isPackLoaded = true
    }

    private func apply(_ snapshot: APISnapshot) {
        if let c = snapshot.child {
            child = ChildProfile(nickname: c.nickname, age: c.age, avatar: c.avatarCode)
            dailyLimitMinutes = c.dailyLimitMin
        } else {
            child = nil
        }
        completedFamilyIDs = snapshot.completedFamilies
        collectedMonsters = snapshot.collectedMonsters
        var mapped: [String: WordProgress] = [:]
        for (wordID, item) in snapshot.progress {
            mapped[wordID] = WordProgress(
                wordID: wordID,
                status: item.status,
                correctCount: item.correctCount,
                wrongCount: item.wrongCount,
                streakCount: item.streakCount,
                spellCount: item.spellCount ?? 0,
                reviewIntervalDays: item.reviewIntervalDays,
                nextReviewAt: APIDate.parse(item.nextReviewAt),
                masteryScore: item.masteryScore
            )
        }
        progress = mapped
        if let pos = snapshot.learningPosition, !pos.familyCode.isEmpty, !pos.wordSpelling.isEmpty {
            learningPosition = LearningPosition(familyID: pos.familyCode, wordID: pos.wordSpelling, stage: min(7, max(1, pos.stage)))
        } else {
            learningPosition = nil
        }
        stats = ServerStats(
            learnedWordCount: snapshot.stats.learnedWordCount,
            masteredWordCount: snapshot.stats.masteredWordCount,
            totalWordCount: snapshot.stats.totalWordCount,
            todayMinutes: snapshot.stats.todayMinutes,
            minutesThisWeek: snapshot.stats.minutesThisWeek,
            weeklyMinutes: snapshot.stats.weeklyMinutes,
            dueReviewWordIDs: snapshot.stats.dueReviewWordIDs
        )
    }

    private func mutate(method: String, path: String, body: [String: Any]) async -> Bool {
        isSyncing = true
        defer { isSyncing = false }
        do {
            let snapshot: APISnapshot = try await APIClient.shared.send(method, path, body: body, authorized: true)
            apply(snapshot)
            isLoaded = true
            return true
        } catch {
            report(error)
            return false
        }
    }

    private func report(_ error: Error) {
        let message = (error as? LocalizedError)?.errorDescription ?? "网络连接失败，请稍后重试"
        lastError = message
        DispatchQueue.main.asyncAfter(deadline: .now() + 3.5) { [weak self] in
            if self?.lastError == message { self?.lastError = nil }
        }
    }

    func clearLocal() {
        pack = .empty
        isPackLoaded = false
        child = nil
        completedFamilyIDs = []
        collectedMonsters = []
        progress = [:]
        learningPosition = nil
        stats = ServerStats()
        dailyLimitMinutes = 15
        hasFinishedTutorial = false
        sessionStars = 0
        isLoaded = false
        lastError = nil
    }

    // MARK: - 写入接口

    @discardableResult
    func updateProfile(_ profile: ChildProfile) async -> Bool {
        let body: [String: Any] = [
            "avatar_code": profile.avatar,
            "nickname": profile.nickname,
            "age": profile.age,
            "daily_limit_min": dailyLimitMinutes
        ]
        return await mutate(method: "PUT", path: "/v1/profile", body: body)
    }

    func updateDailyLimit(_ minutes: Int) async {
        let clamped = min(60, max(5, minutes))
        dailyLimitMinutes = clamped
        let body: [String: Any] = [
            "avatar_code": child?.avatar ?? "teal",
            "nickname": child?.nickname ?? "",
            "age": child?.age ?? 4,
            "daily_limit_min": clamped
        ]
        let ok = await mutate(method: "PUT", path: "/v1/profile", body: body)
        if !ok {
            _ = await refreshState()
        }
    }

    @discardableResult
    func recordAttempt(wordID: String, correct: Bool, stage: Int = 2, durationMs: Int = 0) async -> Bool {
        let body: [String: Any] = [
            "word_spelling": wordID,
            "correct": correct,
            "stage": stage,
            "duration_ms": max(0, durationMs)
        ]
        let ok = await mutate(method: "POST", path: "/v1/progress", body: body)
        if ok && correct { sessionStars += 1 }
        return ok
    }

    /// 保存“上次学到哪里”，下次点开始学习时从同一个单词、同一个环节继续。
    @discardableResult
    func saveLearningPosition(familyID: String, wordID: String, stage: Int) async -> Bool {
        let clamped = min(7, max(1, stage))
        learningPosition = LearningPosition(familyID: familyID, wordID: wordID, stage: clamped)
        let body: [String: Any] = [
            "family_code": familyID,
            "word_spelling": wordID,
            "stage": clamped
        ]
        do {
            let _: APISnapshot = try await APIClient.shared.send("PUT", "/v1/learning-position", body: body, authorized: true)
            return true
        } catch {
            return false
        }
    }

    @discardableResult
    func completeFamily(_ family: WordFamily) async -> Bool {
        await mutate(method: "POST", path: "/v1/complete-family",
                     body: ["family_code": family.id, "play_minutes": 3])
    }

    @discardableResult
    func recordPlay(minutes: Int = 1) async -> Bool {
        await mutate(method: "POST", path: "/v1/sessions", body: ["minutes": max(1, minutes)])
    }

    @discardableResult
    func resetProgress() async -> Bool {
        await mutate(method: "POST", path: "/v1/reset-progress", body: [:])
    }

    @discardableResult
    func deleteAccount() async -> Bool {
        do {
            let _: [String: Bool] = try await APIClient.shared.send("POST", "/v1/account/delete", body: [:], authorized: true)
            clearLocal()
            return true
        } catch {
            report(error)
            return false
        }
    }

    // MARK: - Family / monsters

    func isFamilyUnlocked(_ family: WordFamily) -> Bool {
        guard let index = pack.families.firstIndex(where: { $0.id == family.id }) else { return false }
        if index == 0 { return true }
        return completedFamilyIDs.contains(pack.families[index - 1].id)
    }

    func isFamilyCompleted(_ family: WordFamily) -> Bool {
        completedFamilyIDs.contains(family.id)
    }

    // MARK: - Word progress

    var learnedWordCount: Int { stats.learnedWordCount }
    var masteredWordCount: Int { stats.masteredWordCount }
    var totalWordCount: Int { stats.totalWordCount > 0 ? stats.totalWordCount : pack.allWords.count }

    var dueReviewWords: [Word] {
        let set = Set(stats.dueReviewWordIDs)
        return pack.allWords.filter { set.contains($0.id) }
    }

    // MARK: - Time（全部由服务器统计接口返回）

    var todayMinutes: Int { stats.todayMinutes }
    var minutesThisWeek: Int { stats.minutesThisWeek }
    var weeklyMinutes: [Double] { stats.weeklyMinutes }

    var isTimeLimitReached: Bool {
        dailyLimitMinutes > 0 && todayMinutes >= dailyLimitMinutes
    }
}

enum DayHelper {
    static var calendar: Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.firstWeekday = 2
        return cal
    }

    static func startOfWeek() -> Date {
        let cal = calendar
        let comps = cal.dateComponents([.yearForWeekOfYear, .weekOfYear], from: Date())
        return cal.date(from: comps) ?? Date()
    }
}

// MARK: - Haptics

enum Haptic {
    static func tap() {
        guard UserDefaults.standard.object(forKey: "wm.haptics") as? Bool ?? true else { return }
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    static func success() {
        guard UserDefaults.standard.object(forKey: "wm.haptics") as? Bool ?? true else { return }
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }

    static func warning() {
        guard UserDefaults.standard.object(forKey: "wm.haptics") as? Bool ?? true else { return }
        UINotificationFeedbackGenerator().notificationOccurred(.warning)
    }
}