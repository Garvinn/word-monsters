import Foundation
import Observation

// MARK: - Word pack

/// 一个主题分类（例如 Animals 动物）。内容全部由服务器 /v1/wordpack 从数据库返回。
public struct WordFamily: Codable, Identifiable, Equatable, Sendable {
    public let id: String
    /// 英文分类名，如 "Animals"。
    public let title: String
    /// 中文分类名，如 "动物"。
    public let titleCN: String
    /// 通关奖励怪物的唯一 code，如 "m05"。
    public let monster: String
    /// 怪物形象资源代码，如 "teal"。
    public let monsterImage: String
    /// 怪物名字，如 "Momo"。
    public let monsterName: String
    public let words: [Word]

    public init(id: String, title: String, titleCN: String = "", monster: String, monsterImage: String = "teal", monsterName: String = "Momo", words: [Word]) {
        self.id = id
        self.title = title
        self.titleCN = titleCN
        self.monster = monster
        self.monsterImage = monsterImage
        self.monsterName = monsterName
        self.words = words
    }

    /// 界面上展示的分类名：优先中文，数据库没有中文时回退英文。
    public var tag: String { titleCN.isEmpty ? title : titleCN }

    enum CodingKeys: String, CodingKey {
        case id, title, monster, words
        case titleCN = "title_cn"
        case monsterImage = "monster_image"
        case monsterName = "monster_name"
    }
}

public struct Word: Codable, Identifiable, Equatable, Hashable, Sendable {
    public let id: String
    public let spelling: String
    /// 兼容旧版本地图片资源名；没有对应图片时使用远程图片或 emoji 占位。
    public let image: String
    /// 服务器上的单词图片地址（也支持数据库里直接填外链）。
    public let imageURL: URL?
    /// 没有图片时使用的表情符号。
    public let emoji: String?
    public let meaning: String
    /// 服务器返回的发音地址（原始字符串）。
    public let audio: String?
    /// 解析后的发音 MP3 地址；为空时回退到系统语音合成。
    public let audioURL: URL?

    public init(id: String, spelling: String, image: String = "", imageURL: URL? = nil, emoji: String? = nil, meaning: String, audio: String? = nil, audioURL: URL? = nil) {
        self.id = id
        self.spelling = spelling
        self.image = image
        self.imageURL = imageURL
        self.emoji = emoji
        self.meaning = meaning
        self.audio = audio
        self.audioURL = audioURL
    }

    /// 拼词玩法只使用字母，空格、撇号、连字符不作为字母块。
    public var letters: [Character] { Array(spelling.filter { $0.isLetter }) }

    enum CodingKeys: String, CodingKey {
        case id, spelling, image, emoji, meaning, audio
        case imageURL = "image_url"
        case audioURL = "audio_url"
    }
}

public extension Word {
    /// 用于匹配同一分类里其余字母相同的单词（若存在）。
    var tail: String { String(letters.dropFirst()) }
}

public struct WordPack: Codable, Equatable, Sendable {
    public let families: [WordFamily]

    public init(families: [WordFamily]) {
        self.families = families
    }

    public var allWords: [Word] { families.flatMap(\.words) }

    public func family(id: String) -> WordFamily? { families.first { $0.id == id } }

    public static let empty = WordPack(families: [])
}

// MARK: - Child profile

public struct ChildProfile: Codable, Equatable, Identifiable, Sendable {
    public let id: UUID
    public var nickname: String
    /// 3...6，决定起始难度与每次游玩时长。
    public var age: Int
    public var avatar: String

    public init(id: UUID = UUID(), nickname: String = "", age: Int = 4, avatar: String = "teal") {
        self.id = id
        self.nickname = nickname
        self.age = age
        self.avatar = avatar
    }

    public var displayName: String {
        nickname.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "宝贝" : nickname
    }
}

public enum ChildAge: Int, CaseIterable, Identifiable {
    case three = 3
    case four = 4
    case five = 5
    case six = 6

    public var id: Int { rawValue }

    /// 每次游玩的最长时长（分钟）。
    public var defaultSessionMinutes: Int {
        switch self {
        case .three, .four: return 10
        case .five, .six: return 15
        }
    }
}

public enum MonsterCode: String, CaseIterable, Identifiable, Sendable {
    case teal
    case pink
    case purple
    case orange

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .teal: return "小青"
        case .pink: return "小粉"
        case .purple: return "小紫"
        case .orange: return "小橙"
        }
    }
}

// MARK: - Spelling

/// 一轮拼词的状态。界面只根据这个状态渲染，不自己记业务数据。
@Observable
public final class SpellingModel {
    public enum Phase: Equatable {
        case look
        case spell
        case celebrate
        case done
    }

    public struct Tile: Identifiable, Equatable {
        public let id: UUID
        public let letter: Character
        public var isPlaced: Bool

        public init(letter: Character, isPlaced: Bool = false) {
            id = UUID()
            self.letter = letter
            self.isPlaced = isPlaced
        }
    }

    public let word: Word
    public private(set) var phase: Phase
    public private(set) var filled: [Character?]
    public private(set) var tiles: [Tile]
    public var wrongTileID: UUID?
    public var highlightedSlot: Int?

    public init(word: Word, distractor: Character? = nil, startsAt phase: Phase = .spell) {
        self.word = word
        self.phase = phase
        filled = Array(repeating: nil, count: word.letters.count)
        var letters = word.letters.map { Tile(letter: $0) }
        if let distractor, !word.letters.contains(distractor) {
            letters.append(Tile(letter: distractor))
        }
        tiles = letters.shuffled()
    }

    public var isComplete: Bool { filled.allSatisfy { $0 != nil } }

    public func targetSlot(for letter: Character) -> Int? {
        for (index, expected) in word.letters.enumerated() where filled[index] == nil && expected == letter {
            return index
        }
        return nil
    }

    /// 下一个需要填写的空位（点击模式必须按顺序填写）。
    public var nextEmptySlot: Int? {
        filled.firstIndex(where: { $0 == nil })
    }

    /// 只允许把字母放到下一个空位；字母不匹配时返回 false。
    @discardableResult
    public func dropNext(_ tile: Tile) -> Bool {
        guard let slot = nextEmptySlot else { return false }
        return drop(tile, intoSlot: slot)
    }

    @discardableResult
    public func drop(_ tile: Tile, intoSlot index: Int) -> Bool {
        guard phase == .spell, filled[index] == nil, word.letters[index] == tile.letter else {
            return false
        }
        filled[index] = tile.letter
        if let position = tiles.firstIndex(where: { $0.id == tile.id }) {
            tiles[position].isPlaced = true
        }
        if isComplete { phase = .celebrate }
        return true
    }

    public func startSpell() { phase = .spell }
    public func reset() {
        filled = Array(repeating: nil, count: word.letters.count)
        tiles = tiles.map { Tile(letter: $0.letter) }.shuffled()
        wrongTileID = nil
        highlightedSlot = nil
        phase = .spell
    }
    public func finish() { phase = .done }
}
